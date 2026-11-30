import 'dart:developer' as developer;

import 'package:drift/drift.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../database/app_database.dart';
import '../security/security_log_sanitizer.dart';
import 'deal_number.dart';
import 'device_installation.dart';
import 'identifiers.dart';
import 'uuid_service.dart';

/// Service responsible for device provisioning, persistent device UUID & prefix allocation,
/// and atomic offline-safe deal numbering.
///
/// Invariants (CT-020 / DL-08 / SEC-AUTH-05):
/// - Every installation has an immutable RFC 4122 device UUID and a unique persistent prefix.
/// - Prefix begins with 'DSK' on desktop and 'MOB' on mobile.
/// - Two same-platform installations under the same dealer receive distinct prefixes (e.g. DSK, DSK2).
/// - Deal numbers are permanent: `D-<device_prefix>-<sequence>`.
/// - Local atomic counter prevents duplicate deal numbers across installations and sessions.
class DeviceEnrollmentService {
  DeviceEnrollmentService({
    required AppDatabase database,
    required this.uuidService,
    FlutterSecureStorage? secureStorage,
    SupabaseClient? supabaseClient,
    this.remotePrefixFetcher,
    this.remotePrefixProvisioner,
    this.defaultPlatform,
  }) : _db = database,
       _storage =
           secureStorage ??
           const FlutterSecureStorage(
             aOptions: AndroidOptions(resetOnError: true),
             mOptions: MacOsOptions(usesDataProtectionKeychain: false),
           ),
       _supabase = supabaseClient;

  final AppDatabase _db;
  final UuidService uuidService;
  final FlutterSecureStorage _storage;
  final SupabaseClient? _supabase;
  final Future<Set<String>> Function(String? dealerId)? remotePrefixFetcher;
  final Future<({String deviceId, String prefix})> Function(
    String dealerId,
    String deviceUuid,
    DevicePlatform platform,
  )?
  remotePrefixProvisioner;
  final DevicePlatform? defaultPlatform;

  static const String _keyDeviceId = 'installation_device_id';
  static const String _keyDeviceUuid = 'installation_device_uuid';
  static const String _keyDevicePrefix = 'installation_device_prefix';

  /// In-memory fallback if platform secure storage is unavailable
  static final Map<String, String> _memoryFallback = {};

  DeviceInstallation? _cachedDevice;

  /// Returns the cached active device installation, or null if not yet enrolled.
  DeviceInstallation? get currentDevice => _cachedDevice;

  /// Pure deterministic allocation of the next available prefix for the platform.
  /// Example:
  /// - desktop with [] -> 'DSK'
  /// - desktop with ['DSK'] -> 'DSK2'
  /// - desktop with ['DSK', 'DSK2'] -> 'DSK3'
  /// - mobile with [] -> 'MOB'
  /// - mobile with ['MOB'] -> 'MOB2'
  static String allocateNextPrefix({
    required DevicePlatform platform,
    required Iterable<String> existingPrefixes,
  }) {
    final base = platform.basePrefix;
    final normalized = existingPrefixes
        .map((p) => p.trim().toUpperCase())
        .toSet();

    if (!normalized.contains(base)) {
      return base;
    }

    var counter = 2;
    while (normalized.contains('$base$counter')) {
      counter++;
    }
    return '$base$counter';
  }

  /// Gets the currently enrolled device or enrolls a new device installation.
  ///
  /// Reinstall and persistence policy:
  /// 1. Reads local SQLite and secure storage. If an enrolled identity exists, restores it.
  /// 2. If no identity exists, generates a fresh UUID, queries existing dealer prefixes from Supabase
  ///    (or local DB if offline), allocates the next unique prefix, and registers it.
  Future<DeviceInstallation> getOrEnrollDevice({
    DevicePlatform? targetPlatform,
    String? dealerId,
  }) async {
    if (_cachedDevice != null) {
      return _cachedDevice!;
    }

    final ownerId = dealerId ?? _supabase?.auth.currentUser?.id;
    final platform =
        targetPlatform ?? defaultPlatform ?? DevicePlatform.current();

    // 1. Try restoring from local SQLite database
    final localDevices = await _db.select(_db.devices).get();
    if (localDevices.isNotEmpty) {
      final active = localDevices.firstWhere(
        (d) => d.isActive,
        orElse: () => localDevices.first,
      );

      final installation = DeviceInstallation(
        id: DeviceId(active.id),
        deviceUuid: active.deviceUuid,
        devicePrefix: active.devicePrefix,
        platform: active.devicePrefix.startsWith('MOB')
            ? DevicePlatform.mobile
            : DevicePlatform.desktop,
        nextDealSeq: active.nextDealSeq,
        isActive: active.isActive,
        createdAt: active.createdAt,
      );

      // Ensure secure storage has current credentials
      await _writeStorage(_keyDeviceId, installation.id.value);
      await _writeStorage(_keyDeviceUuid, installation.deviceUuid);
      await _writeStorage(_keyDevicePrefix, installation.devicePrefix);

      _cachedDevice = installation;
      return installation;
    }

    // 2. Try restoring from Secure Storage
    final storedId = await _readStorage(_keyDeviceId);
    final storedUuid = await _readStorage(_keyDeviceUuid);
    final storedPrefix = await _readStorage(_keyDevicePrefix);

    if (storedId != null && storedUuid != null && storedPrefix != null) {
      final now = DateTime.now();
      final installation = DeviceInstallation(
        id: DeviceId(storedId),
        deviceUuid: storedUuid,
        devicePrefix: storedPrefix,
        platform: storedPrefix.startsWith('MOB')
            ? DevicePlatform.mobile
            : DevicePlatform.desktop,
        nextDealSeq: 1,
        isActive: true,
        createdAt: now,
      );

      // Persist restored record into local database
      await _db
          .into(_db.devices)
          .insert(
            DevicesCompanion(
              id: Value(installation.id.value),
              deviceUuid: Value(installation.deviceUuid),
              devicePrefix: Value(installation.devicePrefix),
              nextDealSeq: const Value(1),
              isActive: const Value(true),
              createdAt: Value(now),
            ),
          );

      _cachedDevice = installation;
      return installation;
    }

    // 3. New Installation: Allocate new unique prefix and register
    var newDeviceId = uuidService.generateDeviceId();
    final newDeviceUuid = uuidService.generate();

    String allocatedPrefix;
    // Attempt remote atomic prefix provisioning (CT-020 / CT-030) if connected to Supabase
    if (remotePrefixProvisioner != null && ownerId != null) {
      final provisioned = await remotePrefixProvisioner!(
        ownerId,
        newDeviceUuid,
        platform,
      );
      if (provisioned.prefix.isEmpty || provisioned.deviceId.isEmpty) {
        throw StateError(
          'Cloud device provisioning returned no unique prefix.',
        );
      }
      allocatedPrefix = provisioned.prefix;
      newDeviceId = DeviceId(provisioned.deviceId);
    } else if (_supabase != null && ownerId != null) {
      final res = await _supabase.rpc(
        'provision_device_prefix',
        params: {
          'p_device_uuid': newDeviceUuid,
          'p_platform': platform.name.toUpperCase(),
        },
      );
      final remotePrefix = res is Map ? res['device_prefix'] as String? : null;
      final remoteId = res is Map ? res['device_id']?.toString() : null;
      if (remotePrefix == null || remotePrefix.isEmpty || remoteId == null) {
        throw StateError(
          'Cloud device provisioning returned no unique prefix.',
        );
      }
      allocatedPrefix = remotePrefix;
      newDeviceId = DeviceId(remoteId);
    } else {
      final existingPrefixes = await _fetchExistingPrefixes(ownerId);
      allocatedPrefix = allocateNextPrefix(
        platform: platform,
        existingPrefixes: existingPrefixes,
      );
    }

    final now = DateTime.now();
    final newInstallation = DeviceInstallation(
      id: newDeviceId,
      deviceUuid: newDeviceUuid,
      devicePrefix: allocatedPrefix,
      platform: platform,
      nextDealSeq: 1,
      isActive: true,
      createdAt: now,
    );

    // Persist to local database
    await _db
        .into(_db.devices)
        .insert(
          DevicesCompanion(
            id: Value(newInstallation.id.value),
            deviceUuid: Value(newInstallation.deviceUuid),
            devicePrefix: Value(newInstallation.devicePrefix),
            nextDealSeq: const Value(1),
            isActive: const Value(true),
            createdAt: Value(now),
          ),
        );

    // Persist to secure storage
    await _writeStorage(_keyDeviceId, newInstallation.id.value);
    await _writeStorage(_keyDeviceUuid, newInstallation.deviceUuid);
    await _writeStorage(_keyDevicePrefix, newInstallation.devicePrefix);

    // Register with remote Supabase if online and dealerId available
    await _registerRemoteDevice(newInstallation, ownerId);

    _cachedDevice = newInstallation;
    return newInstallation;
  }

  /// Allocates the next permanent [DealNumber] atomically using the local SQLite transaction.
  /// Guarantees monotonic increasing sequence and zero collisions.
  Future<DealNumber> allocateNextDealNumber({
    DevicePlatform? targetPlatform,
  }) async {
    final device = await getOrEnrollDevice(targetPlatform: targetPlatform);

    return _db.transaction(() async {
      final rows = await (_db.select(
        _db.devices,
      )..where((tbl) => tbl.id.equals(device.id.value))).get();

      final current = rows.first;
      var currentSeq = current.nextDealSeq;
      DealNumber dealNumber;

      // Ensure that even if manual records or sync rows exist, we never collide with an existing dealNumber
      while (true) {
        dealNumber = DealNumber.fromSequence(
          prefix: current.devicePrefix,
          sequence: currentSeq,
        );
        final existing = await (_db.select(
          _db.deals,
        )..where((d) => d.dealNumber.equals(dealNumber.formatted))).get();
        if (existing.isEmpty) {
          break;
        }
        currentSeq++;
      }

      await (_db.update(_db.devices)
            ..where((tbl) => tbl.id.equals(device.id.value)))
          .write(DevicesCompanion(nextDealSeq: Value(currentSeq + 1)));

      _cachedDevice = _cachedDevice?.copyWith(nextDealSeq: currentSeq + 1);
      return dealNumber;
    });
  }

  /// Returns the next [DealNumber] that will be allocated without advancing the counter.
  Future<DealNumber> peekNextDealNumber({
    DevicePlatform? targetPlatform,
  }) async {
    final device = await getOrEnrollDevice(targetPlatform: targetPlatform);
    final rows = await (_db.select(
      _db.devices,
    )..where((tbl) => tbl.id.equals(device.id.value))).get();
    final current = rows.isNotEmpty ? rows.first : null;
    final seq = current?.nextDealSeq ?? device.nextDealSeq;
    final prefix = current?.devicePrefix ?? device.devicePrefix;

    return DealNumber.fromSequence(prefix: prefix, sequence: seq);
  }

  Future<Set<String>> _fetchExistingPrefixes(String? dealerId) async {
    final fetcher = remotePrefixFetcher;
    if (fetcher != null) {
      return fetcher(dealerId);
    }

    final prefixes = <String>{};

    // Check remote Supabase if available
    if (_supabase != null && dealerId != null) {
      try {
        final response = await _supabase
            .from('devices')
            .select('device_prefix')
            .eq('dealer_id', dealerId);

        for (final row in response) {
          final prefix = row['device_prefix'] as String?;
          if (prefix != null && prefix.isNotEmpty) {
            prefixes.add(prefix);
          }
        }
      } catch (e) {
        developer.log(
          'Failed to fetch remote device prefixes: $e. Falling back to local.',
          name: 'DeviceEnrollmentService',
        );
      }
    }

    // Check local database
    final local = await _db.select(_db.devices).get();
    for (final row in local) {
      prefixes.add(row.devicePrefix);
    }

    return prefixes;
  }

  Future<void> _registerRemoteDevice(
    DeviceInstallation device,
    String? dealerId,
  ) async {
    if (_supabase == null || dealerId == null) return;
    try {
      await _supabase.from('devices').upsert({
        'id': device.id.value,
        'dealer_id': dealerId,
        'device_uuid': device.deviceUuid,
        'device_prefix': device.devicePrefix,
        'next_deal_seq': device.nextDealSeq,
        'is_active': device.isActive,
        'created_at': device.createdAt.toIso8601String(),
      });
    } catch (e) {
      developer.log(
        'Remote device registration failed ($e). Local record preserved for sync outbox.',
        name: 'DeviceEnrollmentService',
      );
    }
  }

  Future<void> _writeStorage(String key, String value) async {
    try {
      await _storage.write(key: key, value: value);
    } on PlatformException catch (e) {
      developer.log(
        SecurityLogSanitizer.sanitize(
          'FlutterSecureStorage write failed ($e). Using in-memory fallback.',
        ),
        name: 'DeviceEnrollmentService',
      );
      _memoryFallback[key] = value;
    } catch (e) {
      developer.log(
        SecurityLogSanitizer.sanitize(
          'Unexpected storage write failure ($e). Using in-memory fallback.',
        ),
        name: 'DeviceEnrollmentService',
      );
      _memoryFallback[key] = value;
    }
  }

  Future<String?> _readStorage(String key) async {
    try {
      final val = await _storage.read(key: key);
      if (val != null) return val;
    } on PlatformException catch (e) {
      developer.log(
        SecurityLogSanitizer.sanitize(
          'FlutterSecureStorage read failed ($e). Reading from in-memory fallback.',
        ),
        name: 'DeviceEnrollmentService',
      );
    } catch (e) {
      developer.log(
        SecurityLogSanitizer.sanitize(
          'Unexpected storage read failure ($e). Reading from in-memory fallback.',
        ),
        name: 'DeviceEnrollmentService',
      );
    }
    return _memoryFallback[key];
  }
}
