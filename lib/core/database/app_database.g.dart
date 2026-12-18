// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $DealerProfilesTable extends DealerProfiles
    with TableInfo<$DealerProfilesTable, DealerProfile> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DealerProfilesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _businessNameMeta = const VerificationMeta(
    'businessName',
  );
  @override
  late final GeneratedColumn<String> businessName = GeneratedColumn<String>(
    'business_name',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 1,
      maxTextLength: 200,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contactPhoneMeta = const VerificationMeta(
    'contactPhone',
  );
  @override
  late final GeneratedColumn<String> contactPhone = GeneratedColumn<String>(
    'contact_phone',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _addressMeta = const VerificationMeta(
    'address',
  );
  @override
  late final GeneratedColumn<String> address = GeneratedColumn<String>(
    'address',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _currencyMeta = const VerificationMeta(
    'currency',
  );
  @override
  late final GeneratedColumn<String> currency = GeneratedColumn<String>(
    'currency',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('PKR'),
  );
  static const VerificationMeta _weightUnitMeta = const VerificationMeta(
    'weightUnit',
  );
  @override
  late final GeneratedColumn<String> weightUnit = GeneratedColumn<String>(
    'weight_unit',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('MT'),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    businessName,
    contactPhone,
    address,
    currency,
    weightUnit,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'dealer_profiles';
  @override
  VerificationContext validateIntegrity(
    Insertable<DealerProfile> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('business_name')) {
      context.handle(
        _businessNameMeta,
        businessName.isAcceptableOrUnknown(
          data['business_name']!,
          _businessNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_businessNameMeta);
    }
    if (data.containsKey('contact_phone')) {
      context.handle(
        _contactPhoneMeta,
        contactPhone.isAcceptableOrUnknown(
          data['contact_phone']!,
          _contactPhoneMeta,
        ),
      );
    }
    if (data.containsKey('address')) {
      context.handle(
        _addressMeta,
        address.isAcceptableOrUnknown(data['address']!, _addressMeta),
      );
    }
    if (data.containsKey('currency')) {
      context.handle(
        _currencyMeta,
        currency.isAcceptableOrUnknown(data['currency']!, _currencyMeta),
      );
    }
    if (data.containsKey('weight_unit')) {
      context.handle(
        _weightUnitMeta,
        weightUnit.isAcceptableOrUnknown(data['weight_unit']!, _weightUnitMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DealerProfile map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DealerProfile(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      businessName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}business_name'],
      )!,
      contactPhone: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}contact_phone'],
      ),
      address: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}address'],
      ),
      currency: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}currency'],
      )!,
      weightUnit: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}weight_unit'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $DealerProfilesTable createAlias(String alias) {
    return $DealerProfilesTable(attachedDatabase, alias);
  }
}

class DealerProfile extends DataClass implements Insertable<DealerProfile> {
  final String id;
  final String businessName;
  final String? contactPhone;
  final String? address;
  final String currency;
  final String weightUnit;
  final DateTime createdAt;
  final DateTime updatedAt;
  const DealerProfile({
    required this.id,
    required this.businessName,
    this.contactPhone,
    this.address,
    required this.currency,
    required this.weightUnit,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['business_name'] = Variable<String>(businessName);
    if (!nullToAbsent || contactPhone != null) {
      map['contact_phone'] = Variable<String>(contactPhone);
    }
    if (!nullToAbsent || address != null) {
      map['address'] = Variable<String>(address);
    }
    map['currency'] = Variable<String>(currency);
    map['weight_unit'] = Variable<String>(weightUnit);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  DealerProfilesCompanion toCompanion(bool nullToAbsent) {
    return DealerProfilesCompanion(
      id: Value(id),
      businessName: Value(businessName),
      contactPhone: contactPhone == null && nullToAbsent
          ? const Value.absent()
          : Value(contactPhone),
      address: address == null && nullToAbsent
          ? const Value.absent()
          : Value(address),
      currency: Value(currency),
      weightUnit: Value(weightUnit),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory DealerProfile.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DealerProfile(
      id: serializer.fromJson<String>(json['id']),
      businessName: serializer.fromJson<String>(json['businessName']),
      contactPhone: serializer.fromJson<String?>(json['contactPhone']),
      address: serializer.fromJson<String?>(json['address']),
      currency: serializer.fromJson<String>(json['currency']),
      weightUnit: serializer.fromJson<String>(json['weightUnit']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'businessName': serializer.toJson<String>(businessName),
      'contactPhone': serializer.toJson<String?>(contactPhone),
      'address': serializer.toJson<String?>(address),
      'currency': serializer.toJson<String>(currency),
      'weightUnit': serializer.toJson<String>(weightUnit),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  DealerProfile copyWith({
    String? id,
    String? businessName,
    Value<String?> contactPhone = const Value.absent(),
    Value<String?> address = const Value.absent(),
    String? currency,
    String? weightUnit,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => DealerProfile(
    id: id ?? this.id,
    businessName: businessName ?? this.businessName,
    contactPhone: contactPhone.present ? contactPhone.value : this.contactPhone,
    address: address.present ? address.value : this.address,
    currency: currency ?? this.currency,
    weightUnit: weightUnit ?? this.weightUnit,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  DealerProfile copyWithCompanion(DealerProfilesCompanion data) {
    return DealerProfile(
      id: data.id.present ? data.id.value : this.id,
      businessName: data.businessName.present
          ? data.businessName.value
          : this.businessName,
      contactPhone: data.contactPhone.present
          ? data.contactPhone.value
          : this.contactPhone,
      address: data.address.present ? data.address.value : this.address,
      currency: data.currency.present ? data.currency.value : this.currency,
      weightUnit: data.weightUnit.present
          ? data.weightUnit.value
          : this.weightUnit,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DealerProfile(')
          ..write('id: $id, ')
          ..write('businessName: $businessName, ')
          ..write('contactPhone: $contactPhone, ')
          ..write('address: $address, ')
          ..write('currency: $currency, ')
          ..write('weightUnit: $weightUnit, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    businessName,
    contactPhone,
    address,
    currency,
    weightUnit,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DealerProfile &&
          other.id == this.id &&
          other.businessName == this.businessName &&
          other.contactPhone == this.contactPhone &&
          other.address == this.address &&
          other.currency == this.currency &&
          other.weightUnit == this.weightUnit &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class DealerProfilesCompanion extends UpdateCompanion<DealerProfile> {
  final Value<String> id;
  final Value<String> businessName;
  final Value<String?> contactPhone;
  final Value<String?> address;
  final Value<String> currency;
  final Value<String> weightUnit;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const DealerProfilesCompanion({
    this.id = const Value.absent(),
    this.businessName = const Value.absent(),
    this.contactPhone = const Value.absent(),
    this.address = const Value.absent(),
    this.currency = const Value.absent(),
    this.weightUnit = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DealerProfilesCompanion.insert({
    required String id,
    required String businessName,
    this.contactPhone = const Value.absent(),
    this.address = const Value.absent(),
    this.currency = const Value.absent(),
    this.weightUnit = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       businessName = Value(businessName),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<DealerProfile> custom({
    Expression<String>? id,
    Expression<String>? businessName,
    Expression<String>? contactPhone,
    Expression<String>? address,
    Expression<String>? currency,
    Expression<String>? weightUnit,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (businessName != null) 'business_name': businessName,
      if (contactPhone != null) 'contact_phone': contactPhone,
      if (address != null) 'address': address,
      if (currency != null) 'currency': currency,
      if (weightUnit != null) 'weight_unit': weightUnit,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DealerProfilesCompanion copyWith({
    Value<String>? id,
    Value<String>? businessName,
    Value<String?>? contactPhone,
    Value<String?>? address,
    Value<String>? currency,
    Value<String>? weightUnit,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return DealerProfilesCompanion(
      id: id ?? this.id,
      businessName: businessName ?? this.businessName,
      contactPhone: contactPhone ?? this.contactPhone,
      address: address ?? this.address,
      currency: currency ?? this.currency,
      weightUnit: weightUnit ?? this.weightUnit,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (businessName.present) {
      map['business_name'] = Variable<String>(businessName.value);
    }
    if (contactPhone.present) {
      map['contact_phone'] = Variable<String>(contactPhone.value);
    }
    if (address.present) {
      map['address'] = Variable<String>(address.value);
    }
    if (currency.present) {
      map['currency'] = Variable<String>(currency.value);
    }
    if (weightUnit.present) {
      map['weight_unit'] = Variable<String>(weightUnit.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DealerProfilesCompanion(')
          ..write('id: $id, ')
          ..write('businessName: $businessName, ')
          ..write('contactPhone: $contactPhone, ')
          ..write('address: $address, ')
          ..write('currency: $currency, ')
          ..write('weightUnit: $weightUnit, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DevicesTable extends Devices with TableInfo<$DevicesTable, Device> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DevicesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deviceUuidMeta = const VerificationMeta(
    'deviceUuid',
  );
  @override
  late final GeneratedColumn<String> deviceUuid = GeneratedColumn<String>(
    'device_uuid',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _devicePrefixMeta = const VerificationMeta(
    'devicePrefix',
  );
  @override
  late final GeneratedColumn<String> devicePrefix = GeneratedColumn<String>(
    'device_prefix',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _nextDealSeqMeta = const VerificationMeta(
    'nextDealSeq',
  );
  @override
  late final GeneratedColumn<int> nextDealSeq = GeneratedColumn<int>(
    'next_deal_seq',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _isActiveMeta = const VerificationMeta(
    'isActive',
  );
  @override
  late final GeneratedColumn<bool> isActive = GeneratedColumn<bool>(
    'is_active',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_active" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    deviceUuid,
    devicePrefix,
    nextDealSeq,
    isActive,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'devices';
  @override
  VerificationContext validateIntegrity(
    Insertable<Device> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('device_uuid')) {
      context.handle(
        _deviceUuidMeta,
        deviceUuid.isAcceptableOrUnknown(data['device_uuid']!, _deviceUuidMeta),
      );
    } else if (isInserting) {
      context.missing(_deviceUuidMeta);
    }
    if (data.containsKey('device_prefix')) {
      context.handle(
        _devicePrefixMeta,
        devicePrefix.isAcceptableOrUnknown(
          data['device_prefix']!,
          _devicePrefixMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_devicePrefixMeta);
    }
    if (data.containsKey('next_deal_seq')) {
      context.handle(
        _nextDealSeqMeta,
        nextDealSeq.isAcceptableOrUnknown(
          data['next_deal_seq']!,
          _nextDealSeqMeta,
        ),
      );
    }
    if (data.containsKey('is_active')) {
      context.handle(
        _isActiveMeta,
        isActive.isAcceptableOrUnknown(data['is_active']!, _isActiveMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Device map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Device(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      deviceUuid: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_uuid'],
      )!,
      devicePrefix: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_prefix'],
      )!,
      nextDealSeq: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}next_deal_seq'],
      )!,
      isActive: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_active'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $DevicesTable createAlias(String alias) {
    return $DevicesTable(attachedDatabase, alias);
  }
}

class Device extends DataClass implements Insertable<Device> {
  final String id;
  final String deviceUuid;
  final String devicePrefix;
  final int nextDealSeq;
  final bool isActive;
  final DateTime createdAt;
  const Device({
    required this.id,
    required this.deviceUuid,
    required this.devicePrefix,
    required this.nextDealSeq,
    required this.isActive,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['device_uuid'] = Variable<String>(deviceUuid);
    map['device_prefix'] = Variable<String>(devicePrefix);
    map['next_deal_seq'] = Variable<int>(nextDealSeq);
    map['is_active'] = Variable<bool>(isActive);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  DevicesCompanion toCompanion(bool nullToAbsent) {
    return DevicesCompanion(
      id: Value(id),
      deviceUuid: Value(deviceUuid),
      devicePrefix: Value(devicePrefix),
      nextDealSeq: Value(nextDealSeq),
      isActive: Value(isActive),
      createdAt: Value(createdAt),
    );
  }

  factory Device.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Device(
      id: serializer.fromJson<String>(json['id']),
      deviceUuid: serializer.fromJson<String>(json['deviceUuid']),
      devicePrefix: serializer.fromJson<String>(json['devicePrefix']),
      nextDealSeq: serializer.fromJson<int>(json['nextDealSeq']),
      isActive: serializer.fromJson<bool>(json['isActive']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'deviceUuid': serializer.toJson<String>(deviceUuid),
      'devicePrefix': serializer.toJson<String>(devicePrefix),
      'nextDealSeq': serializer.toJson<int>(nextDealSeq),
      'isActive': serializer.toJson<bool>(isActive),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  Device copyWith({
    String? id,
    String? deviceUuid,
    String? devicePrefix,
    int? nextDealSeq,
    bool? isActive,
    DateTime? createdAt,
  }) => Device(
    id: id ?? this.id,
    deviceUuid: deviceUuid ?? this.deviceUuid,
    devicePrefix: devicePrefix ?? this.devicePrefix,
    nextDealSeq: nextDealSeq ?? this.nextDealSeq,
    isActive: isActive ?? this.isActive,
    createdAt: createdAt ?? this.createdAt,
  );
  Device copyWithCompanion(DevicesCompanion data) {
    return Device(
      id: data.id.present ? data.id.value : this.id,
      deviceUuid: data.deviceUuid.present
          ? data.deviceUuid.value
          : this.deviceUuid,
      devicePrefix: data.devicePrefix.present
          ? data.devicePrefix.value
          : this.devicePrefix,
      nextDealSeq: data.nextDealSeq.present
          ? data.nextDealSeq.value
          : this.nextDealSeq,
      isActive: data.isActive.present ? data.isActive.value : this.isActive,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Device(')
          ..write('id: $id, ')
          ..write('deviceUuid: $deviceUuid, ')
          ..write('devicePrefix: $devicePrefix, ')
          ..write('nextDealSeq: $nextDealSeq, ')
          ..write('isActive: $isActive, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    deviceUuid,
    devicePrefix,
    nextDealSeq,
    isActive,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Device &&
          other.id == this.id &&
          other.deviceUuid == this.deviceUuid &&
          other.devicePrefix == this.devicePrefix &&
          other.nextDealSeq == this.nextDealSeq &&
          other.isActive == this.isActive &&
          other.createdAt == this.createdAt);
}

class DevicesCompanion extends UpdateCompanion<Device> {
  final Value<String> id;
  final Value<String> deviceUuid;
  final Value<String> devicePrefix;
  final Value<int> nextDealSeq;
  final Value<bool> isActive;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const DevicesCompanion({
    this.id = const Value.absent(),
    this.deviceUuid = const Value.absent(),
    this.devicePrefix = const Value.absent(),
    this.nextDealSeq = const Value.absent(),
    this.isActive = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DevicesCompanion.insert({
    required String id,
    required String deviceUuid,
    required String devicePrefix,
    this.nextDealSeq = const Value.absent(),
    this.isActive = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       deviceUuid = Value(deviceUuid),
       devicePrefix = Value(devicePrefix),
       createdAt = Value(createdAt);
  static Insertable<Device> custom({
    Expression<String>? id,
    Expression<String>? deviceUuid,
    Expression<String>? devicePrefix,
    Expression<int>? nextDealSeq,
    Expression<bool>? isActive,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (deviceUuid != null) 'device_uuid': deviceUuid,
      if (devicePrefix != null) 'device_prefix': devicePrefix,
      if (nextDealSeq != null) 'next_deal_seq': nextDealSeq,
      if (isActive != null) 'is_active': isActive,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DevicesCompanion copyWith({
    Value<String>? id,
    Value<String>? deviceUuid,
    Value<String>? devicePrefix,
    Value<int>? nextDealSeq,
    Value<bool>? isActive,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return DevicesCompanion(
      id: id ?? this.id,
      deviceUuid: deviceUuid ?? this.deviceUuid,
      devicePrefix: devicePrefix ?? this.devicePrefix,
      nextDealSeq: nextDealSeq ?? this.nextDealSeq,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (deviceUuid.present) {
      map['device_uuid'] = Variable<String>(deviceUuid.value);
    }
    if (devicePrefix.present) {
      map['device_prefix'] = Variable<String>(devicePrefix.value);
    }
    if (nextDealSeq.present) {
      map['next_deal_seq'] = Variable<int>(nextDealSeq.value);
    }
    if (isActive.present) {
      map['is_active'] = Variable<bool>(isActive.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DevicesCompanion(')
          ..write('id: $id, ')
          ..write('deviceUuid: $deviceUuid, ')
          ..write('devicePrefix: $devicePrefix, ')
          ..write('nextDealSeq: $nextDealSeq, ')
          ..write('isActive: $isActive, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SystemSettingsTable extends SystemSettings
    with TableInfo<$SystemSettingsTable, SystemSetting> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SystemSettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'system_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<SystemSetting> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  SystemSetting map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SystemSetting(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $SystemSettingsTable createAlias(String alias) {
    return $SystemSettingsTable(attachedDatabase, alias);
  }
}

class SystemSetting extends DataClass implements Insertable<SystemSetting> {
  final String key;
  final String value;
  final DateTime updatedAt;
  const SystemSetting({
    required this.key,
    required this.value,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  SystemSettingsCompanion toCompanion(bool nullToAbsent) {
    return SystemSettingsCompanion(
      key: Value(key),
      value: Value(value),
      updatedAt: Value(updatedAt),
    );
  }

  factory SystemSetting.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SystemSetting(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  SystemSetting copyWith({String? key, String? value, DateTime? updatedAt}) =>
      SystemSetting(
        key: key ?? this.key,
        value: value ?? this.value,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  SystemSetting copyWithCompanion(SystemSettingsCompanion data) {
    return SystemSetting(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SystemSetting(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SystemSetting &&
          other.key == this.key &&
          other.value == this.value &&
          other.updatedAt == this.updatedAt);
}

class SystemSettingsCompanion extends UpdateCompanion<SystemSetting> {
  final Value<String> key;
  final Value<String> value;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const SystemSettingsCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SystemSettingsCompanion.insert({
    required String key,
    required String value,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value),
       updatedAt = Value(updatedAt);
  static Insertable<SystemSetting> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SystemSettingsCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return SystemSettingsCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SystemSettingsCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AccountingPeriodsTable extends AccountingPeriods
    with TableInfo<$AccountingPeriodsTable, AccountingPeriod> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AccountingPeriodsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _periodNameMeta = const VerificationMeta(
    'periodName',
  );
  @override
  late final GeneratedColumn<String> periodName = GeneratedColumn<String>(
    'period_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startDateMeta = const VerificationMeta(
    'startDate',
  );
  @override
  late final GeneratedColumn<String> startDate = GeneratedColumn<String>(
    'start_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endDateMeta = const VerificationMeta(
    'endDate',
  );
  @override
  late final GeneratedColumn<String> endDate = GeneratedColumn<String>(
    'end_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isClosedMeta = const VerificationMeta(
    'isClosed',
  );
  @override
  late final GeneratedColumn<bool> isClosed = GeneratedColumn<bool>(
    'is_closed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_closed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _closedAtMeta = const VerificationMeta(
    'closedAt',
  );
  @override
  late final GeneratedColumn<DateTime> closedAt = GeneratedColumn<DateTime>(
    'closed_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _closedByMeta = const VerificationMeta(
    'closedBy',
  );
  @override
  late final GeneratedColumn<String> closedBy = GeneratedColumn<String>(
    'closed_by',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    periodName,
    startDate,
    endDate,
    isClosed,
    closedAt,
    closedBy,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'accounting_periods';
  @override
  VerificationContext validateIntegrity(
    Insertable<AccountingPeriod> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('period_name')) {
      context.handle(
        _periodNameMeta,
        periodName.isAcceptableOrUnknown(data['period_name']!, _periodNameMeta),
      );
    } else if (isInserting) {
      context.missing(_periodNameMeta);
    }
    if (data.containsKey('start_date')) {
      context.handle(
        _startDateMeta,
        startDate.isAcceptableOrUnknown(data['start_date']!, _startDateMeta),
      );
    } else if (isInserting) {
      context.missing(_startDateMeta);
    }
    if (data.containsKey('end_date')) {
      context.handle(
        _endDateMeta,
        endDate.isAcceptableOrUnknown(data['end_date']!, _endDateMeta),
      );
    } else if (isInserting) {
      context.missing(_endDateMeta);
    }
    if (data.containsKey('is_closed')) {
      context.handle(
        _isClosedMeta,
        isClosed.isAcceptableOrUnknown(data['is_closed']!, _isClosedMeta),
      );
    }
    if (data.containsKey('closed_at')) {
      context.handle(
        _closedAtMeta,
        closedAt.isAcceptableOrUnknown(data['closed_at']!, _closedAtMeta),
      );
    }
    if (data.containsKey('closed_by')) {
      context.handle(
        _closedByMeta,
        closedBy.isAcceptableOrUnknown(data['closed_by']!, _closedByMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AccountingPeriod map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AccountingPeriod(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      periodName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}period_name'],
      )!,
      startDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}start_date'],
      )!,
      endDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}end_date'],
      )!,
      isClosed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_closed'],
      )!,
      closedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}closed_at'],
      ),
      closedBy: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}closed_by'],
      ),
    );
  }

  @override
  $AccountingPeriodsTable createAlias(String alias) {
    return $AccountingPeriodsTable(attachedDatabase, alias);
  }
}

class AccountingPeriod extends DataClass
    implements Insertable<AccountingPeriod> {
  final String id;
  final String periodName;
  final String startDate;
  final String endDate;
  final bool isClosed;
  final DateTime? closedAt;
  final String? closedBy;
  const AccountingPeriod({
    required this.id,
    required this.periodName,
    required this.startDate,
    required this.endDate,
    required this.isClosed,
    this.closedAt,
    this.closedBy,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['period_name'] = Variable<String>(periodName);
    map['start_date'] = Variable<String>(startDate);
    map['end_date'] = Variable<String>(endDate);
    map['is_closed'] = Variable<bool>(isClosed);
    if (!nullToAbsent || closedAt != null) {
      map['closed_at'] = Variable<DateTime>(closedAt);
    }
    if (!nullToAbsent || closedBy != null) {
      map['closed_by'] = Variable<String>(closedBy);
    }
    return map;
  }

  AccountingPeriodsCompanion toCompanion(bool nullToAbsent) {
    return AccountingPeriodsCompanion(
      id: Value(id),
      periodName: Value(periodName),
      startDate: Value(startDate),
      endDate: Value(endDate),
      isClosed: Value(isClosed),
      closedAt: closedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(closedAt),
      closedBy: closedBy == null && nullToAbsent
          ? const Value.absent()
          : Value(closedBy),
    );
  }

  factory AccountingPeriod.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AccountingPeriod(
      id: serializer.fromJson<String>(json['id']),
      periodName: serializer.fromJson<String>(json['periodName']),
      startDate: serializer.fromJson<String>(json['startDate']),
      endDate: serializer.fromJson<String>(json['endDate']),
      isClosed: serializer.fromJson<bool>(json['isClosed']),
      closedAt: serializer.fromJson<DateTime?>(json['closedAt']),
      closedBy: serializer.fromJson<String?>(json['closedBy']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'periodName': serializer.toJson<String>(periodName),
      'startDate': serializer.toJson<String>(startDate),
      'endDate': serializer.toJson<String>(endDate),
      'isClosed': serializer.toJson<bool>(isClosed),
      'closedAt': serializer.toJson<DateTime?>(closedAt),
      'closedBy': serializer.toJson<String?>(closedBy),
    };
  }

  AccountingPeriod copyWith({
    String? id,
    String? periodName,
    String? startDate,
    String? endDate,
    bool? isClosed,
    Value<DateTime?> closedAt = const Value.absent(),
    Value<String?> closedBy = const Value.absent(),
  }) => AccountingPeriod(
    id: id ?? this.id,
    periodName: periodName ?? this.periodName,
    startDate: startDate ?? this.startDate,
    endDate: endDate ?? this.endDate,
    isClosed: isClosed ?? this.isClosed,
    closedAt: closedAt.present ? closedAt.value : this.closedAt,
    closedBy: closedBy.present ? closedBy.value : this.closedBy,
  );
  AccountingPeriod copyWithCompanion(AccountingPeriodsCompanion data) {
    return AccountingPeriod(
      id: data.id.present ? data.id.value : this.id,
      periodName: data.periodName.present
          ? data.periodName.value
          : this.periodName,
      startDate: data.startDate.present ? data.startDate.value : this.startDate,
      endDate: data.endDate.present ? data.endDate.value : this.endDate,
      isClosed: data.isClosed.present ? data.isClosed.value : this.isClosed,
      closedAt: data.closedAt.present ? data.closedAt.value : this.closedAt,
      closedBy: data.closedBy.present ? data.closedBy.value : this.closedBy,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AccountingPeriod(')
          ..write('id: $id, ')
          ..write('periodName: $periodName, ')
          ..write('startDate: $startDate, ')
          ..write('endDate: $endDate, ')
          ..write('isClosed: $isClosed, ')
          ..write('closedAt: $closedAt, ')
          ..write('closedBy: $closedBy')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    periodName,
    startDate,
    endDate,
    isClosed,
    closedAt,
    closedBy,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AccountingPeriod &&
          other.id == this.id &&
          other.periodName == this.periodName &&
          other.startDate == this.startDate &&
          other.endDate == this.endDate &&
          other.isClosed == this.isClosed &&
          other.closedAt == this.closedAt &&
          other.closedBy == this.closedBy);
}

class AccountingPeriodsCompanion extends UpdateCompanion<AccountingPeriod> {
  final Value<String> id;
  final Value<String> periodName;
  final Value<String> startDate;
  final Value<String> endDate;
  final Value<bool> isClosed;
  final Value<DateTime?> closedAt;
  final Value<String?> closedBy;
  final Value<int> rowid;
  const AccountingPeriodsCompanion({
    this.id = const Value.absent(),
    this.periodName = const Value.absent(),
    this.startDate = const Value.absent(),
    this.endDate = const Value.absent(),
    this.isClosed = const Value.absent(),
    this.closedAt = const Value.absent(),
    this.closedBy = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AccountingPeriodsCompanion.insert({
    required String id,
    required String periodName,
    required String startDate,
    required String endDate,
    this.isClosed = const Value.absent(),
    this.closedAt = const Value.absent(),
    this.closedBy = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       periodName = Value(periodName),
       startDate = Value(startDate),
       endDate = Value(endDate);
  static Insertable<AccountingPeriod> custom({
    Expression<String>? id,
    Expression<String>? periodName,
    Expression<String>? startDate,
    Expression<String>? endDate,
    Expression<bool>? isClosed,
    Expression<DateTime>? closedAt,
    Expression<String>? closedBy,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (periodName != null) 'period_name': periodName,
      if (startDate != null) 'start_date': startDate,
      if (endDate != null) 'end_date': endDate,
      if (isClosed != null) 'is_closed': isClosed,
      if (closedAt != null) 'closed_at': closedAt,
      if (closedBy != null) 'closed_by': closedBy,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AccountingPeriodsCompanion copyWith({
    Value<String>? id,
    Value<String>? periodName,
    Value<String>? startDate,
    Value<String>? endDate,
    Value<bool>? isClosed,
    Value<DateTime?>? closedAt,
    Value<String?>? closedBy,
    Value<int>? rowid,
  }) {
    return AccountingPeriodsCompanion(
      id: id ?? this.id,
      periodName: periodName ?? this.periodName,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      isClosed: isClosed ?? this.isClosed,
      closedAt: closedAt ?? this.closedAt,
      closedBy: closedBy ?? this.closedBy,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (periodName.present) {
      map['period_name'] = Variable<String>(periodName.value);
    }
    if (startDate.present) {
      map['start_date'] = Variable<String>(startDate.value);
    }
    if (endDate.present) {
      map['end_date'] = Variable<String>(endDate.value);
    }
    if (isClosed.present) {
      map['is_closed'] = Variable<bool>(isClosed.value);
    }
    if (closedAt.present) {
      map['closed_at'] = Variable<DateTime>(closedAt.value);
    }
    if (closedBy.present) {
      map['closed_by'] = Variable<String>(closedBy.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AccountingPeriodsCompanion(')
          ..write('id: $id, ')
          ..write('periodName: $periodName, ')
          ..write('startDate: $startDate, ')
          ..write('endDate: $endDate, ')
          ..write('isClosed: $isClosed, ')
          ..write('closedAt: $closedAt, ')
          ..write('closedBy: $closedBy, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PartiesTable extends Parties with TableInfo<$PartiesTable, Party> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PartiesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dealerIdMeta = const VerificationMeta(
    'dealerId',
  );
  @override
  late final GeneratedColumn<String> dealerId = GeneratedColumn<String>(
    'dealer_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 1,
      maxTextLength: 200,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _normalizedNameMeta = const VerificationMeta(
    'normalizedName',
  );
  @override
  late final GeneratedColumn<String> normalizedName = GeneratedColumn<String>(
    'normalized_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _phoneMeta = const VerificationMeta('phone');
  @override
  late final GeneratedColumn<String> phone = GeneratedColumn<String>(
    'phone',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _emailMeta = const VerificationMeta('email');
  @override
  late final GeneratedColumn<String> email = GeneratedColumn<String>(
    'email',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _addressMeta = const VerificationMeta(
    'address',
  );
  @override
  late final GeneratedColumn<String> address = GeneratedColumn<String>(
    'address',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isSupplierMeta = const VerificationMeta(
    'isSupplier',
  );
  @override
  late final GeneratedColumn<bool> isSupplier = GeneratedColumn<bool>(
    'is_supplier',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_supplier" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isCustomerMeta = const VerificationMeta(
    'isCustomer',
  );
  @override
  late final GeneratedColumn<bool> isCustomer = GeneratedColumn<bool>(
    'is_customer',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_customer" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isTransporterMeta = const VerificationMeta(
    'isTransporter',
  );
  @override
  late final GeneratedColumn<bool> isTransporter = GeneratedColumn<bool>(
    'is_transporter',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_transporter" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isMinerMeta = const VerificationMeta(
    'isMiner',
  );
  @override
  late final GeneratedColumn<bool> isMiner = GeneratedColumn<bool>(
    'is_miner',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_miner" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isServiceProviderMeta = const VerificationMeta(
    'isServiceProvider',
  );
  @override
  late final GeneratedColumn<bool> isServiceProvider = GeneratedColumn<bool>(
    'is_service_provider',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_service_provider" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _archivedAtMeta = const VerificationMeta(
    'archivedAt',
  );
  @override
  late final GeneratedColumn<DateTime> archivedAt = GeneratedColumn<DateTime>(
    'archived_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    dealerId,
    name,
    normalizedName,
    phone,
    email,
    address,
    notes,
    isSupplier,
    isCustomer,
    isTransporter,
    isMiner,
    isServiceProvider,
    archivedAt,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'parties';
  @override
  VerificationContext validateIntegrity(
    Insertable<Party> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('dealer_id')) {
      context.handle(
        _dealerIdMeta,
        dealerId.isAcceptableOrUnknown(data['dealer_id']!, _dealerIdMeta),
      );
    } else if (isInserting) {
      context.missing(_dealerIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('normalized_name')) {
      context.handle(
        _normalizedNameMeta,
        normalizedName.isAcceptableOrUnknown(
          data['normalized_name']!,
          _normalizedNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_normalizedNameMeta);
    }
    if (data.containsKey('phone')) {
      context.handle(
        _phoneMeta,
        phone.isAcceptableOrUnknown(data['phone']!, _phoneMeta),
      );
    }
    if (data.containsKey('email')) {
      context.handle(
        _emailMeta,
        email.isAcceptableOrUnknown(data['email']!, _emailMeta),
      );
    }
    if (data.containsKey('address')) {
      context.handle(
        _addressMeta,
        address.isAcceptableOrUnknown(data['address']!, _addressMeta),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('is_supplier')) {
      context.handle(
        _isSupplierMeta,
        isSupplier.isAcceptableOrUnknown(data['is_supplier']!, _isSupplierMeta),
      );
    }
    if (data.containsKey('is_customer')) {
      context.handle(
        _isCustomerMeta,
        isCustomer.isAcceptableOrUnknown(data['is_customer']!, _isCustomerMeta),
      );
    }
    if (data.containsKey('is_transporter')) {
      context.handle(
        _isTransporterMeta,
        isTransporter.isAcceptableOrUnknown(
          data['is_transporter']!,
          _isTransporterMeta,
        ),
      );
    }
    if (data.containsKey('is_miner')) {
      context.handle(
        _isMinerMeta,
        isMiner.isAcceptableOrUnknown(data['is_miner']!, _isMinerMeta),
      );
    }
    if (data.containsKey('is_service_provider')) {
      context.handle(
        _isServiceProviderMeta,
        isServiceProvider.isAcceptableOrUnknown(
          data['is_service_provider']!,
          _isServiceProviderMeta,
        ),
      );
    }
    if (data.containsKey('archived_at')) {
      context.handle(
        _archivedAtMeta,
        archivedAt.isAcceptableOrUnknown(data['archived_at']!, _archivedAtMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Party map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Party(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      dealerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dealer_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      normalizedName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}normalized_name'],
      )!,
      phone: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}phone'],
      ),
      email: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}email'],
      ),
      address: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}address'],
      ),
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      ),
      isSupplier: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_supplier'],
      )!,
      isCustomer: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_customer'],
      )!,
      isTransporter: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_transporter'],
      )!,
      isMiner: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_miner'],
      )!,
      isServiceProvider: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_service_provider'],
      )!,
      archivedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}archived_at'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $PartiesTable createAlias(String alias) {
    return $PartiesTable(attachedDatabase, alias);
  }
}

class Party extends DataClass implements Insertable<Party> {
  final String id;
  final String dealerId;
  final String name;
  final String normalizedName;
  final String? phone;
  final String? email;
  final String? address;
  final String? notes;
  final bool isSupplier;
  final bool isCustomer;
  final bool isTransporter;
  final bool isMiner;
  final bool isServiceProvider;
  final DateTime? archivedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  const Party({
    required this.id,
    required this.dealerId,
    required this.name,
    required this.normalizedName,
    this.phone,
    this.email,
    this.address,
    this.notes,
    required this.isSupplier,
    required this.isCustomer,
    required this.isTransporter,
    required this.isMiner,
    required this.isServiceProvider,
    this.archivedAt,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['dealer_id'] = Variable<String>(dealerId);
    map['name'] = Variable<String>(name);
    map['normalized_name'] = Variable<String>(normalizedName);
    if (!nullToAbsent || phone != null) {
      map['phone'] = Variable<String>(phone);
    }
    if (!nullToAbsent || email != null) {
      map['email'] = Variable<String>(email);
    }
    if (!nullToAbsent || address != null) {
      map['address'] = Variable<String>(address);
    }
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    map['is_supplier'] = Variable<bool>(isSupplier);
    map['is_customer'] = Variable<bool>(isCustomer);
    map['is_transporter'] = Variable<bool>(isTransporter);
    map['is_miner'] = Variable<bool>(isMiner);
    map['is_service_provider'] = Variable<bool>(isServiceProvider);
    if (!nullToAbsent || archivedAt != null) {
      map['archived_at'] = Variable<DateTime>(archivedAt);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  PartiesCompanion toCompanion(bool nullToAbsent) {
    return PartiesCompanion(
      id: Value(id),
      dealerId: Value(dealerId),
      name: Value(name),
      normalizedName: Value(normalizedName),
      phone: phone == null && nullToAbsent
          ? const Value.absent()
          : Value(phone),
      email: email == null && nullToAbsent
          ? const Value.absent()
          : Value(email),
      address: address == null && nullToAbsent
          ? const Value.absent()
          : Value(address),
      notes: notes == null && nullToAbsent
          ? const Value.absent()
          : Value(notes),
      isSupplier: Value(isSupplier),
      isCustomer: Value(isCustomer),
      isTransporter: Value(isTransporter),
      isMiner: Value(isMiner),
      isServiceProvider: Value(isServiceProvider),
      archivedAt: archivedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(archivedAt),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory Party.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Party(
      id: serializer.fromJson<String>(json['id']),
      dealerId: serializer.fromJson<String>(json['dealerId']),
      name: serializer.fromJson<String>(json['name']),
      normalizedName: serializer.fromJson<String>(json['normalizedName']),
      phone: serializer.fromJson<String?>(json['phone']),
      email: serializer.fromJson<String?>(json['email']),
      address: serializer.fromJson<String?>(json['address']),
      notes: serializer.fromJson<String?>(json['notes']),
      isSupplier: serializer.fromJson<bool>(json['isSupplier']),
      isCustomer: serializer.fromJson<bool>(json['isCustomer']),
      isTransporter: serializer.fromJson<bool>(json['isTransporter']),
      isMiner: serializer.fromJson<bool>(json['isMiner']),
      isServiceProvider: serializer.fromJson<bool>(json['isServiceProvider']),
      archivedAt: serializer.fromJson<DateTime?>(json['archivedAt']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'dealerId': serializer.toJson<String>(dealerId),
      'name': serializer.toJson<String>(name),
      'normalizedName': serializer.toJson<String>(normalizedName),
      'phone': serializer.toJson<String?>(phone),
      'email': serializer.toJson<String?>(email),
      'address': serializer.toJson<String?>(address),
      'notes': serializer.toJson<String?>(notes),
      'isSupplier': serializer.toJson<bool>(isSupplier),
      'isCustomer': serializer.toJson<bool>(isCustomer),
      'isTransporter': serializer.toJson<bool>(isTransporter),
      'isMiner': serializer.toJson<bool>(isMiner),
      'isServiceProvider': serializer.toJson<bool>(isServiceProvider),
      'archivedAt': serializer.toJson<DateTime?>(archivedAt),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  Party copyWith({
    String? id,
    String? dealerId,
    String? name,
    String? normalizedName,
    Value<String?> phone = const Value.absent(),
    Value<String?> email = const Value.absent(),
    Value<String?> address = const Value.absent(),
    Value<String?> notes = const Value.absent(),
    bool? isSupplier,
    bool? isCustomer,
    bool? isTransporter,
    bool? isMiner,
    bool? isServiceProvider,
    Value<DateTime?> archivedAt = const Value.absent(),
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => Party(
    id: id ?? this.id,
    dealerId: dealerId ?? this.dealerId,
    name: name ?? this.name,
    normalizedName: normalizedName ?? this.normalizedName,
    phone: phone.present ? phone.value : this.phone,
    email: email.present ? email.value : this.email,
    address: address.present ? address.value : this.address,
    notes: notes.present ? notes.value : this.notes,
    isSupplier: isSupplier ?? this.isSupplier,
    isCustomer: isCustomer ?? this.isCustomer,
    isTransporter: isTransporter ?? this.isTransporter,
    isMiner: isMiner ?? this.isMiner,
    isServiceProvider: isServiceProvider ?? this.isServiceProvider,
    archivedAt: archivedAt.present ? archivedAt.value : this.archivedAt,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  Party copyWithCompanion(PartiesCompanion data) {
    return Party(
      id: data.id.present ? data.id.value : this.id,
      dealerId: data.dealerId.present ? data.dealerId.value : this.dealerId,
      name: data.name.present ? data.name.value : this.name,
      normalizedName: data.normalizedName.present
          ? data.normalizedName.value
          : this.normalizedName,
      phone: data.phone.present ? data.phone.value : this.phone,
      email: data.email.present ? data.email.value : this.email,
      address: data.address.present ? data.address.value : this.address,
      notes: data.notes.present ? data.notes.value : this.notes,
      isSupplier: data.isSupplier.present
          ? data.isSupplier.value
          : this.isSupplier,
      isCustomer: data.isCustomer.present
          ? data.isCustomer.value
          : this.isCustomer,
      isTransporter: data.isTransporter.present
          ? data.isTransporter.value
          : this.isTransporter,
      isMiner: data.isMiner.present ? data.isMiner.value : this.isMiner,
      isServiceProvider: data.isServiceProvider.present
          ? data.isServiceProvider.value
          : this.isServiceProvider,
      archivedAt: data.archivedAt.present
          ? data.archivedAt.value
          : this.archivedAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Party(')
          ..write('id: $id, ')
          ..write('dealerId: $dealerId, ')
          ..write('name: $name, ')
          ..write('normalizedName: $normalizedName, ')
          ..write('phone: $phone, ')
          ..write('email: $email, ')
          ..write('address: $address, ')
          ..write('notes: $notes, ')
          ..write('isSupplier: $isSupplier, ')
          ..write('isCustomer: $isCustomer, ')
          ..write('isTransporter: $isTransporter, ')
          ..write('isMiner: $isMiner, ')
          ..write('isServiceProvider: $isServiceProvider, ')
          ..write('archivedAt: $archivedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    dealerId,
    name,
    normalizedName,
    phone,
    email,
    address,
    notes,
    isSupplier,
    isCustomer,
    isTransporter,
    isMiner,
    isServiceProvider,
    archivedAt,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Party &&
          other.id == this.id &&
          other.dealerId == this.dealerId &&
          other.name == this.name &&
          other.normalizedName == this.normalizedName &&
          other.phone == this.phone &&
          other.email == this.email &&
          other.address == this.address &&
          other.notes == this.notes &&
          other.isSupplier == this.isSupplier &&
          other.isCustomer == this.isCustomer &&
          other.isTransporter == this.isTransporter &&
          other.isMiner == this.isMiner &&
          other.isServiceProvider == this.isServiceProvider &&
          other.archivedAt == this.archivedAt &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class PartiesCompanion extends UpdateCompanion<Party> {
  final Value<String> id;
  final Value<String> dealerId;
  final Value<String> name;
  final Value<String> normalizedName;
  final Value<String?> phone;
  final Value<String?> email;
  final Value<String?> address;
  final Value<String?> notes;
  final Value<bool> isSupplier;
  final Value<bool> isCustomer;
  final Value<bool> isTransporter;
  final Value<bool> isMiner;
  final Value<bool> isServiceProvider;
  final Value<DateTime?> archivedAt;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const PartiesCompanion({
    this.id = const Value.absent(),
    this.dealerId = const Value.absent(),
    this.name = const Value.absent(),
    this.normalizedName = const Value.absent(),
    this.phone = const Value.absent(),
    this.email = const Value.absent(),
    this.address = const Value.absent(),
    this.notes = const Value.absent(),
    this.isSupplier = const Value.absent(),
    this.isCustomer = const Value.absent(),
    this.isTransporter = const Value.absent(),
    this.isMiner = const Value.absent(),
    this.isServiceProvider = const Value.absent(),
    this.archivedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PartiesCompanion.insert({
    required String id,
    required String dealerId,
    required String name,
    required String normalizedName,
    this.phone = const Value.absent(),
    this.email = const Value.absent(),
    this.address = const Value.absent(),
    this.notes = const Value.absent(),
    this.isSupplier = const Value.absent(),
    this.isCustomer = const Value.absent(),
    this.isTransporter = const Value.absent(),
    this.isMiner = const Value.absent(),
    this.isServiceProvider = const Value.absent(),
    this.archivedAt = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       dealerId = Value(dealerId),
       name = Value(name),
       normalizedName = Value(normalizedName),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<Party> custom({
    Expression<String>? id,
    Expression<String>? dealerId,
    Expression<String>? name,
    Expression<String>? normalizedName,
    Expression<String>? phone,
    Expression<String>? email,
    Expression<String>? address,
    Expression<String>? notes,
    Expression<bool>? isSupplier,
    Expression<bool>? isCustomer,
    Expression<bool>? isTransporter,
    Expression<bool>? isMiner,
    Expression<bool>? isServiceProvider,
    Expression<DateTime>? archivedAt,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (dealerId != null) 'dealer_id': dealerId,
      if (name != null) 'name': name,
      if (normalizedName != null) 'normalized_name': normalizedName,
      if (phone != null) 'phone': phone,
      if (email != null) 'email': email,
      if (address != null) 'address': address,
      if (notes != null) 'notes': notes,
      if (isSupplier != null) 'is_supplier': isSupplier,
      if (isCustomer != null) 'is_customer': isCustomer,
      if (isTransporter != null) 'is_transporter': isTransporter,
      if (isMiner != null) 'is_miner': isMiner,
      if (isServiceProvider != null) 'is_service_provider': isServiceProvider,
      if (archivedAt != null) 'archived_at': archivedAt,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PartiesCompanion copyWith({
    Value<String>? id,
    Value<String>? dealerId,
    Value<String>? name,
    Value<String>? normalizedName,
    Value<String?>? phone,
    Value<String?>? email,
    Value<String?>? address,
    Value<String?>? notes,
    Value<bool>? isSupplier,
    Value<bool>? isCustomer,
    Value<bool>? isTransporter,
    Value<bool>? isMiner,
    Value<bool>? isServiceProvider,
    Value<DateTime?>? archivedAt,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return PartiesCompanion(
      id: id ?? this.id,
      dealerId: dealerId ?? this.dealerId,
      name: name ?? this.name,
      normalizedName: normalizedName ?? this.normalizedName,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      address: address ?? this.address,
      notes: notes ?? this.notes,
      isSupplier: isSupplier ?? this.isSupplier,
      isCustomer: isCustomer ?? this.isCustomer,
      isTransporter: isTransporter ?? this.isTransporter,
      isMiner: isMiner ?? this.isMiner,
      isServiceProvider: isServiceProvider ?? this.isServiceProvider,
      archivedAt: archivedAt ?? this.archivedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (dealerId.present) {
      map['dealer_id'] = Variable<String>(dealerId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (normalizedName.present) {
      map['normalized_name'] = Variable<String>(normalizedName.value);
    }
    if (phone.present) {
      map['phone'] = Variable<String>(phone.value);
    }
    if (email.present) {
      map['email'] = Variable<String>(email.value);
    }
    if (address.present) {
      map['address'] = Variable<String>(address.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (isSupplier.present) {
      map['is_supplier'] = Variable<bool>(isSupplier.value);
    }
    if (isCustomer.present) {
      map['is_customer'] = Variable<bool>(isCustomer.value);
    }
    if (isTransporter.present) {
      map['is_transporter'] = Variable<bool>(isTransporter.value);
    }
    if (isMiner.present) {
      map['is_miner'] = Variable<bool>(isMiner.value);
    }
    if (isServiceProvider.present) {
      map['is_service_provider'] = Variable<bool>(isServiceProvider.value);
    }
    if (archivedAt.present) {
      map['archived_at'] = Variable<DateTime>(archivedAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PartiesCompanion(')
          ..write('id: $id, ')
          ..write('dealerId: $dealerId, ')
          ..write('name: $name, ')
          ..write('normalizedName: $normalizedName, ')
          ..write('phone: $phone, ')
          ..write('email: $email, ')
          ..write('address: $address, ')
          ..write('notes: $notes, ')
          ..write('isSupplier: $isSupplier, ')
          ..write('isCustomer: $isCustomer, ')
          ..write('isTransporter: $isTransporter, ')
          ..write('isMiner: $isMiner, ')
          ..write('isServiceProvider: $isServiceProvider, ')
          ..write('archivedAt: $archivedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TrucksTable extends Trucks with TableInfo<$TrucksTable, Truck> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TrucksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _plateNumberMeta = const VerificationMeta(
    'plateNumber',
  );
  @override
  late final GeneratedColumn<String> plateNumber = GeneratedColumn<String>(
    'plate_number',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _archivedAtMeta = const VerificationMeta(
    'archivedAt',
  );
  @override
  late final GeneratedColumn<DateTime> archivedAt = GeneratedColumn<DateTime>(
    'archived_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    plateNumber,
    notes,
    archivedAt,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'trucks';
  @override
  VerificationContext validateIntegrity(
    Insertable<Truck> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('plate_number')) {
      context.handle(
        _plateNumberMeta,
        plateNumber.isAcceptableOrUnknown(
          data['plate_number']!,
          _plateNumberMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_plateNumberMeta);
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('archived_at')) {
      context.handle(
        _archivedAtMeta,
        archivedAt.isAcceptableOrUnknown(data['archived_at']!, _archivedAtMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Truck map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Truck(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      plateNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}plate_number'],
      )!,
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      ),
      archivedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}archived_at'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $TrucksTable createAlias(String alias) {
    return $TrucksTable(attachedDatabase, alias);
  }
}

class Truck extends DataClass implements Insertable<Truck> {
  final String id;
  final String plateNumber;
  final String? notes;
  final DateTime? archivedAt;
  final DateTime createdAt;
  const Truck({
    required this.id,
    required this.plateNumber,
    this.notes,
    this.archivedAt,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['plate_number'] = Variable<String>(plateNumber);
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    if (!nullToAbsent || archivedAt != null) {
      map['archived_at'] = Variable<DateTime>(archivedAt);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  TrucksCompanion toCompanion(bool nullToAbsent) {
    return TrucksCompanion(
      id: Value(id),
      plateNumber: Value(plateNumber),
      notes: notes == null && nullToAbsent
          ? const Value.absent()
          : Value(notes),
      archivedAt: archivedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(archivedAt),
      createdAt: Value(createdAt),
    );
  }

  factory Truck.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Truck(
      id: serializer.fromJson<String>(json['id']),
      plateNumber: serializer.fromJson<String>(json['plateNumber']),
      notes: serializer.fromJson<String?>(json['notes']),
      archivedAt: serializer.fromJson<DateTime?>(json['archivedAt']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'plateNumber': serializer.toJson<String>(plateNumber),
      'notes': serializer.toJson<String?>(notes),
      'archivedAt': serializer.toJson<DateTime?>(archivedAt),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  Truck copyWith({
    String? id,
    String? plateNumber,
    Value<String?> notes = const Value.absent(),
    Value<DateTime?> archivedAt = const Value.absent(),
    DateTime? createdAt,
  }) => Truck(
    id: id ?? this.id,
    plateNumber: plateNumber ?? this.plateNumber,
    notes: notes.present ? notes.value : this.notes,
    archivedAt: archivedAt.present ? archivedAt.value : this.archivedAt,
    createdAt: createdAt ?? this.createdAt,
  );
  Truck copyWithCompanion(TrucksCompanion data) {
    return Truck(
      id: data.id.present ? data.id.value : this.id,
      plateNumber: data.plateNumber.present
          ? data.plateNumber.value
          : this.plateNumber,
      notes: data.notes.present ? data.notes.value : this.notes,
      archivedAt: data.archivedAt.present
          ? data.archivedAt.value
          : this.archivedAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Truck(')
          ..write('id: $id, ')
          ..write('plateNumber: $plateNumber, ')
          ..write('notes: $notes, ')
          ..write('archivedAt: $archivedAt, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, plateNumber, notes, archivedAt, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Truck &&
          other.id == this.id &&
          other.plateNumber == this.plateNumber &&
          other.notes == this.notes &&
          other.archivedAt == this.archivedAt &&
          other.createdAt == this.createdAt);
}

class TrucksCompanion extends UpdateCompanion<Truck> {
  final Value<String> id;
  final Value<String> plateNumber;
  final Value<String?> notes;
  final Value<DateTime?> archivedAt;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const TrucksCompanion({
    this.id = const Value.absent(),
    this.plateNumber = const Value.absent(),
    this.notes = const Value.absent(),
    this.archivedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TrucksCompanion.insert({
    required String id,
    required String plateNumber,
    this.notes = const Value.absent(),
    this.archivedAt = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       plateNumber = Value(plateNumber),
       createdAt = Value(createdAt);
  static Insertable<Truck> custom({
    Expression<String>? id,
    Expression<String>? plateNumber,
    Expression<String>? notes,
    Expression<DateTime>? archivedAt,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (plateNumber != null) 'plate_number': plateNumber,
      if (notes != null) 'notes': notes,
      if (archivedAt != null) 'archived_at': archivedAt,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TrucksCompanion copyWith({
    Value<String>? id,
    Value<String>? plateNumber,
    Value<String?>? notes,
    Value<DateTime?>? archivedAt,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return TrucksCompanion(
      id: id ?? this.id,
      plateNumber: plateNumber ?? this.plateNumber,
      notes: notes ?? this.notes,
      archivedAt: archivedAt ?? this.archivedAt,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (plateNumber.present) {
      map['plate_number'] = Variable<String>(plateNumber.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (archivedAt.present) {
      map['archived_at'] = Variable<DateTime>(archivedAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TrucksCompanion(')
          ..write('id: $id, ')
          ..write('plateNumber: $plateNumber, ')
          ..write('notes: $notes, ')
          ..write('archivedAt: $archivedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DriversTable extends Drivers with TableInfo<$DriversTable, Driver> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DriversTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 1,
      maxTextLength: 200,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _phoneMeta = const VerificationMeta('phone');
  @override
  late final GeneratedColumn<String> phone = GeneratedColumn<String>(
    'phone',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _cnicMeta = const VerificationMeta('cnic');
  @override
  late final GeneratedColumn<String> cnic = GeneratedColumn<String>(
    'cnic',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _archivedAtMeta = const VerificationMeta(
    'archivedAt',
  );
  @override
  late final GeneratedColumn<DateTime> archivedAt = GeneratedColumn<DateTime>(
    'archived_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    phone,
    cnic,
    notes,
    archivedAt,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'drivers';
  @override
  VerificationContext validateIntegrity(
    Insertable<Driver> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('phone')) {
      context.handle(
        _phoneMeta,
        phone.isAcceptableOrUnknown(data['phone']!, _phoneMeta),
      );
    }
    if (data.containsKey('cnic')) {
      context.handle(
        _cnicMeta,
        cnic.isAcceptableOrUnknown(data['cnic']!, _cnicMeta),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('archived_at')) {
      context.handle(
        _archivedAtMeta,
        archivedAt.isAcceptableOrUnknown(data['archived_at']!, _archivedAtMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Driver map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Driver(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      phone: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}phone'],
      ),
      cnic: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cnic'],
      ),
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      ),
      archivedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}archived_at'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $DriversTable createAlias(String alias) {
    return $DriversTable(attachedDatabase, alias);
  }
}

class Driver extends DataClass implements Insertable<Driver> {
  final String id;
  final String name;
  final String? phone;
  final String? cnic;
  final String? notes;
  final DateTime? archivedAt;
  final DateTime createdAt;
  const Driver({
    required this.id,
    required this.name,
    this.phone,
    this.cnic,
    this.notes,
    this.archivedAt,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || phone != null) {
      map['phone'] = Variable<String>(phone);
    }
    if (!nullToAbsent || cnic != null) {
      map['cnic'] = Variable<String>(cnic);
    }
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    if (!nullToAbsent || archivedAt != null) {
      map['archived_at'] = Variable<DateTime>(archivedAt);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  DriversCompanion toCompanion(bool nullToAbsent) {
    return DriversCompanion(
      id: Value(id),
      name: Value(name),
      phone: phone == null && nullToAbsent
          ? const Value.absent()
          : Value(phone),
      cnic: cnic == null && nullToAbsent ? const Value.absent() : Value(cnic),
      notes: notes == null && nullToAbsent
          ? const Value.absent()
          : Value(notes),
      archivedAt: archivedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(archivedAt),
      createdAt: Value(createdAt),
    );
  }

  factory Driver.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Driver(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      phone: serializer.fromJson<String?>(json['phone']),
      cnic: serializer.fromJson<String?>(json['cnic']),
      notes: serializer.fromJson<String?>(json['notes']),
      archivedAt: serializer.fromJson<DateTime?>(json['archivedAt']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'phone': serializer.toJson<String?>(phone),
      'cnic': serializer.toJson<String?>(cnic),
      'notes': serializer.toJson<String?>(notes),
      'archivedAt': serializer.toJson<DateTime?>(archivedAt),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  Driver copyWith({
    String? id,
    String? name,
    Value<String?> phone = const Value.absent(),
    Value<String?> cnic = const Value.absent(),
    Value<String?> notes = const Value.absent(),
    Value<DateTime?> archivedAt = const Value.absent(),
    DateTime? createdAt,
  }) => Driver(
    id: id ?? this.id,
    name: name ?? this.name,
    phone: phone.present ? phone.value : this.phone,
    cnic: cnic.present ? cnic.value : this.cnic,
    notes: notes.present ? notes.value : this.notes,
    archivedAt: archivedAt.present ? archivedAt.value : this.archivedAt,
    createdAt: createdAt ?? this.createdAt,
  );
  Driver copyWithCompanion(DriversCompanion data) {
    return Driver(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      phone: data.phone.present ? data.phone.value : this.phone,
      cnic: data.cnic.present ? data.cnic.value : this.cnic,
      notes: data.notes.present ? data.notes.value : this.notes,
      archivedAt: data.archivedAt.present
          ? data.archivedAt.value
          : this.archivedAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Driver(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('phone: $phone, ')
          ..write('cnic: $cnic, ')
          ..write('notes: $notes, ')
          ..write('archivedAt: $archivedAt, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, name, phone, cnic, notes, archivedAt, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Driver &&
          other.id == this.id &&
          other.name == this.name &&
          other.phone == this.phone &&
          other.cnic == this.cnic &&
          other.notes == this.notes &&
          other.archivedAt == this.archivedAt &&
          other.createdAt == this.createdAt);
}

class DriversCompanion extends UpdateCompanion<Driver> {
  final Value<String> id;
  final Value<String> name;
  final Value<String?> phone;
  final Value<String?> cnic;
  final Value<String?> notes;
  final Value<DateTime?> archivedAt;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const DriversCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.phone = const Value.absent(),
    this.cnic = const Value.absent(),
    this.notes = const Value.absent(),
    this.archivedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DriversCompanion.insert({
    required String id,
    required String name,
    this.phone = const Value.absent(),
    this.cnic = const Value.absent(),
    this.notes = const Value.absent(),
    this.archivedAt = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       createdAt = Value(createdAt);
  static Insertable<Driver> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? phone,
    Expression<String>? cnic,
    Expression<String>? notes,
    Expression<DateTime>? archivedAt,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (phone != null) 'phone': phone,
      if (cnic != null) 'cnic': cnic,
      if (notes != null) 'notes': notes,
      if (archivedAt != null) 'archived_at': archivedAt,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DriversCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String?>? phone,
    Value<String?>? cnic,
    Value<String?>? notes,
    Value<DateTime?>? archivedAt,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return DriversCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      cnic: cnic ?? this.cnic,
      notes: notes ?? this.notes,
      archivedAt: archivedAt ?? this.archivedAt,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (phone.present) {
      map['phone'] = Variable<String>(phone.value);
    }
    if (cnic.present) {
      map['cnic'] = Variable<String>(cnic.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (archivedAt.present) {
      map['archived_at'] = Variable<DateTime>(archivedAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DriversCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('phone: $phone, ')
          ..write('cnic: $cnic, ')
          ..write('notes: $notes, ')
          ..write('archivedAt: $archivedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BankAccountsTable extends BankAccounts
    with TableInfo<$BankAccountsTable, BankAccount> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BankAccountsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dealerIdMeta = const VerificationMeta(
    'dealerId',
  );
  @override
  late final GeneratedColumn<String> dealerId = GeneratedColumn<String>(
    'dealer_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _accountTypeMeta = const VerificationMeta(
    'accountType',
  );
  @override
  late final GeneratedColumn<String> accountType = GeneratedColumn<String>(
    'account_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _accountLabelMeta = const VerificationMeta(
    'accountLabel',
  );
  @override
  late final GeneratedColumn<String> accountLabel = GeneratedColumn<String>(
    'account_label',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 1,
      maxTextLength: 100,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bankNameMeta = const VerificationMeta(
    'bankName',
  );
  @override
  late final GeneratedColumn<String> bankName = GeneratedColumn<String>(
    'bank_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _accountNumberMeta = const VerificationMeta(
    'accountNumber',
  );
  @override
  late final GeneratedColumn<String> accountNumber = GeneratedColumn<String>(
    'account_number',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ibanMeta = const VerificationMeta('iban');
  @override
  late final GeneratedColumn<String> iban = GeneratedColumn<String>(
    'iban',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _branchNameMeta = const VerificationMeta(
    'branchName',
  );
  @override
  late final GeneratedColumn<String> branchName = GeneratedColumn<String>(
    'branch_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isSystemCashMeta = const VerificationMeta(
    'isSystemCash',
  );
  @override
  late final GeneratedColumn<bool> isSystemCash = GeneratedColumn<bool>(
    'is_system_cash',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_system_cash" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _archivedAtMeta = const VerificationMeta(
    'archivedAt',
  );
  @override
  late final GeneratedColumn<DateTime> archivedAt = GeneratedColumn<DateTime>(
    'archived_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    dealerId,
    accountType,
    accountLabel,
    bankName,
    accountNumber,
    iban,
    branchName,
    isSystemCash,
    archivedAt,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'bank_accounts';
  @override
  VerificationContext validateIntegrity(
    Insertable<BankAccount> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('dealer_id')) {
      context.handle(
        _dealerIdMeta,
        dealerId.isAcceptableOrUnknown(data['dealer_id']!, _dealerIdMeta),
      );
    } else if (isInserting) {
      context.missing(_dealerIdMeta);
    }
    if (data.containsKey('account_type')) {
      context.handle(
        _accountTypeMeta,
        accountType.isAcceptableOrUnknown(
          data['account_type']!,
          _accountTypeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_accountTypeMeta);
    }
    if (data.containsKey('account_label')) {
      context.handle(
        _accountLabelMeta,
        accountLabel.isAcceptableOrUnknown(
          data['account_label']!,
          _accountLabelMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_accountLabelMeta);
    }
    if (data.containsKey('bank_name')) {
      context.handle(
        _bankNameMeta,
        bankName.isAcceptableOrUnknown(data['bank_name']!, _bankNameMeta),
      );
    }
    if (data.containsKey('account_number')) {
      context.handle(
        _accountNumberMeta,
        accountNumber.isAcceptableOrUnknown(
          data['account_number']!,
          _accountNumberMeta,
        ),
      );
    }
    if (data.containsKey('iban')) {
      context.handle(
        _ibanMeta,
        iban.isAcceptableOrUnknown(data['iban']!, _ibanMeta),
      );
    }
    if (data.containsKey('branch_name')) {
      context.handle(
        _branchNameMeta,
        branchName.isAcceptableOrUnknown(data['branch_name']!, _branchNameMeta),
      );
    }
    if (data.containsKey('is_system_cash')) {
      context.handle(
        _isSystemCashMeta,
        isSystemCash.isAcceptableOrUnknown(
          data['is_system_cash']!,
          _isSystemCashMeta,
        ),
      );
    }
    if (data.containsKey('archived_at')) {
      context.handle(
        _archivedAtMeta,
        archivedAt.isAcceptableOrUnknown(data['archived_at']!, _archivedAtMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  BankAccount map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BankAccount(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      dealerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dealer_id'],
      )!,
      accountType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}account_type'],
      )!,
      accountLabel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}account_label'],
      )!,
      bankName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}bank_name'],
      ),
      accountNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}account_number'],
      ),
      iban: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}iban'],
      ),
      branchName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}branch_name'],
      ),
      isSystemCash: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_system_cash'],
      )!,
      archivedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}archived_at'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $BankAccountsTable createAlias(String alias) {
    return $BankAccountsTable(attachedDatabase, alias);
  }
}

class BankAccount extends DataClass implements Insertable<BankAccount> {
  final String id;
  final String dealerId;
  final String accountType;
  final String accountLabel;
  final String? bankName;
  final String? accountNumber;
  final String? iban;
  final String? branchName;
  final bool isSystemCash;
  final DateTime? archivedAt;
  final DateTime createdAt;
  const BankAccount({
    required this.id,
    required this.dealerId,
    required this.accountType,
    required this.accountLabel,
    this.bankName,
    this.accountNumber,
    this.iban,
    this.branchName,
    required this.isSystemCash,
    this.archivedAt,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['dealer_id'] = Variable<String>(dealerId);
    map['account_type'] = Variable<String>(accountType);
    map['account_label'] = Variable<String>(accountLabel);
    if (!nullToAbsent || bankName != null) {
      map['bank_name'] = Variable<String>(bankName);
    }
    if (!nullToAbsent || accountNumber != null) {
      map['account_number'] = Variable<String>(accountNumber);
    }
    if (!nullToAbsent || iban != null) {
      map['iban'] = Variable<String>(iban);
    }
    if (!nullToAbsent || branchName != null) {
      map['branch_name'] = Variable<String>(branchName);
    }
    map['is_system_cash'] = Variable<bool>(isSystemCash);
    if (!nullToAbsent || archivedAt != null) {
      map['archived_at'] = Variable<DateTime>(archivedAt);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  BankAccountsCompanion toCompanion(bool nullToAbsent) {
    return BankAccountsCompanion(
      id: Value(id),
      dealerId: Value(dealerId),
      accountType: Value(accountType),
      accountLabel: Value(accountLabel),
      bankName: bankName == null && nullToAbsent
          ? const Value.absent()
          : Value(bankName),
      accountNumber: accountNumber == null && nullToAbsent
          ? const Value.absent()
          : Value(accountNumber),
      iban: iban == null && nullToAbsent ? const Value.absent() : Value(iban),
      branchName: branchName == null && nullToAbsent
          ? const Value.absent()
          : Value(branchName),
      isSystemCash: Value(isSystemCash),
      archivedAt: archivedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(archivedAt),
      createdAt: Value(createdAt),
    );
  }

  factory BankAccount.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BankAccount(
      id: serializer.fromJson<String>(json['id']),
      dealerId: serializer.fromJson<String>(json['dealerId']),
      accountType: serializer.fromJson<String>(json['accountType']),
      accountLabel: serializer.fromJson<String>(json['accountLabel']),
      bankName: serializer.fromJson<String?>(json['bankName']),
      accountNumber: serializer.fromJson<String?>(json['accountNumber']),
      iban: serializer.fromJson<String?>(json['iban']),
      branchName: serializer.fromJson<String?>(json['branchName']),
      isSystemCash: serializer.fromJson<bool>(json['isSystemCash']),
      archivedAt: serializer.fromJson<DateTime?>(json['archivedAt']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'dealerId': serializer.toJson<String>(dealerId),
      'accountType': serializer.toJson<String>(accountType),
      'accountLabel': serializer.toJson<String>(accountLabel),
      'bankName': serializer.toJson<String?>(bankName),
      'accountNumber': serializer.toJson<String?>(accountNumber),
      'iban': serializer.toJson<String?>(iban),
      'branchName': serializer.toJson<String?>(branchName),
      'isSystemCash': serializer.toJson<bool>(isSystemCash),
      'archivedAt': serializer.toJson<DateTime?>(archivedAt),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  BankAccount copyWith({
    String? id,
    String? dealerId,
    String? accountType,
    String? accountLabel,
    Value<String?> bankName = const Value.absent(),
    Value<String?> accountNumber = const Value.absent(),
    Value<String?> iban = const Value.absent(),
    Value<String?> branchName = const Value.absent(),
    bool? isSystemCash,
    Value<DateTime?> archivedAt = const Value.absent(),
    DateTime? createdAt,
  }) => BankAccount(
    id: id ?? this.id,
    dealerId: dealerId ?? this.dealerId,
    accountType: accountType ?? this.accountType,
    accountLabel: accountLabel ?? this.accountLabel,
    bankName: bankName.present ? bankName.value : this.bankName,
    accountNumber: accountNumber.present
        ? accountNumber.value
        : this.accountNumber,
    iban: iban.present ? iban.value : this.iban,
    branchName: branchName.present ? branchName.value : this.branchName,
    isSystemCash: isSystemCash ?? this.isSystemCash,
    archivedAt: archivedAt.present ? archivedAt.value : this.archivedAt,
    createdAt: createdAt ?? this.createdAt,
  );
  BankAccount copyWithCompanion(BankAccountsCompanion data) {
    return BankAccount(
      id: data.id.present ? data.id.value : this.id,
      dealerId: data.dealerId.present ? data.dealerId.value : this.dealerId,
      accountType: data.accountType.present
          ? data.accountType.value
          : this.accountType,
      accountLabel: data.accountLabel.present
          ? data.accountLabel.value
          : this.accountLabel,
      bankName: data.bankName.present ? data.bankName.value : this.bankName,
      accountNumber: data.accountNumber.present
          ? data.accountNumber.value
          : this.accountNumber,
      iban: data.iban.present ? data.iban.value : this.iban,
      branchName: data.branchName.present
          ? data.branchName.value
          : this.branchName,
      isSystemCash: data.isSystemCash.present
          ? data.isSystemCash.value
          : this.isSystemCash,
      archivedAt: data.archivedAt.present
          ? data.archivedAt.value
          : this.archivedAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BankAccount(')
          ..write('id: $id, ')
          ..write('dealerId: $dealerId, ')
          ..write('accountType: $accountType, ')
          ..write('accountLabel: $accountLabel, ')
          ..write('bankName: $bankName, ')
          ..write('accountNumber: $accountNumber, ')
          ..write('iban: $iban, ')
          ..write('branchName: $branchName, ')
          ..write('isSystemCash: $isSystemCash, ')
          ..write('archivedAt: $archivedAt, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    dealerId,
    accountType,
    accountLabel,
    bankName,
    accountNumber,
    iban,
    branchName,
    isSystemCash,
    archivedAt,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BankAccount &&
          other.id == this.id &&
          other.dealerId == this.dealerId &&
          other.accountType == this.accountType &&
          other.accountLabel == this.accountLabel &&
          other.bankName == this.bankName &&
          other.accountNumber == this.accountNumber &&
          other.iban == this.iban &&
          other.branchName == this.branchName &&
          other.isSystemCash == this.isSystemCash &&
          other.archivedAt == this.archivedAt &&
          other.createdAt == this.createdAt);
}

class BankAccountsCompanion extends UpdateCompanion<BankAccount> {
  final Value<String> id;
  final Value<String> dealerId;
  final Value<String> accountType;
  final Value<String> accountLabel;
  final Value<String?> bankName;
  final Value<String?> accountNumber;
  final Value<String?> iban;
  final Value<String?> branchName;
  final Value<bool> isSystemCash;
  final Value<DateTime?> archivedAt;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const BankAccountsCompanion({
    this.id = const Value.absent(),
    this.dealerId = const Value.absent(),
    this.accountType = const Value.absent(),
    this.accountLabel = const Value.absent(),
    this.bankName = const Value.absent(),
    this.accountNumber = const Value.absent(),
    this.iban = const Value.absent(),
    this.branchName = const Value.absent(),
    this.isSystemCash = const Value.absent(),
    this.archivedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BankAccountsCompanion.insert({
    required String id,
    required String dealerId,
    required String accountType,
    required String accountLabel,
    this.bankName = const Value.absent(),
    this.accountNumber = const Value.absent(),
    this.iban = const Value.absent(),
    this.branchName = const Value.absent(),
    this.isSystemCash = const Value.absent(),
    this.archivedAt = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       dealerId = Value(dealerId),
       accountType = Value(accountType),
       accountLabel = Value(accountLabel),
       createdAt = Value(createdAt);
  static Insertable<BankAccount> custom({
    Expression<String>? id,
    Expression<String>? dealerId,
    Expression<String>? accountType,
    Expression<String>? accountLabel,
    Expression<String>? bankName,
    Expression<String>? accountNumber,
    Expression<String>? iban,
    Expression<String>? branchName,
    Expression<bool>? isSystemCash,
    Expression<DateTime>? archivedAt,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (dealerId != null) 'dealer_id': dealerId,
      if (accountType != null) 'account_type': accountType,
      if (accountLabel != null) 'account_label': accountLabel,
      if (bankName != null) 'bank_name': bankName,
      if (accountNumber != null) 'account_number': accountNumber,
      if (iban != null) 'iban': iban,
      if (branchName != null) 'branch_name': branchName,
      if (isSystemCash != null) 'is_system_cash': isSystemCash,
      if (archivedAt != null) 'archived_at': archivedAt,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BankAccountsCompanion copyWith({
    Value<String>? id,
    Value<String>? dealerId,
    Value<String>? accountType,
    Value<String>? accountLabel,
    Value<String?>? bankName,
    Value<String?>? accountNumber,
    Value<String?>? iban,
    Value<String?>? branchName,
    Value<bool>? isSystemCash,
    Value<DateTime?>? archivedAt,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return BankAccountsCompanion(
      id: id ?? this.id,
      dealerId: dealerId ?? this.dealerId,
      accountType: accountType ?? this.accountType,
      accountLabel: accountLabel ?? this.accountLabel,
      bankName: bankName ?? this.bankName,
      accountNumber: accountNumber ?? this.accountNumber,
      iban: iban ?? this.iban,
      branchName: branchName ?? this.branchName,
      isSystemCash: isSystemCash ?? this.isSystemCash,
      archivedAt: archivedAt ?? this.archivedAt,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (dealerId.present) {
      map['dealer_id'] = Variable<String>(dealerId.value);
    }
    if (accountType.present) {
      map['account_type'] = Variable<String>(accountType.value);
    }
    if (accountLabel.present) {
      map['account_label'] = Variable<String>(accountLabel.value);
    }
    if (bankName.present) {
      map['bank_name'] = Variable<String>(bankName.value);
    }
    if (accountNumber.present) {
      map['account_number'] = Variable<String>(accountNumber.value);
    }
    if (iban.present) {
      map['iban'] = Variable<String>(iban.value);
    }
    if (branchName.present) {
      map['branch_name'] = Variable<String>(branchName.value);
    }
    if (isSystemCash.present) {
      map['is_system_cash'] = Variable<bool>(isSystemCash.value);
    }
    if (archivedAt.present) {
      map['archived_at'] = Variable<DateTime>(archivedAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BankAccountsCompanion(')
          ..write('id: $id, ')
          ..write('dealerId: $dealerId, ')
          ..write('accountType: $accountType, ')
          ..write('accountLabel: $accountLabel, ')
          ..write('bankName: $bankName, ')
          ..write('accountNumber: $accountNumber, ')
          ..write('iban: $iban, ')
          ..write('branchName: $branchName, ')
          ..write('isSystemCash: $isSystemCash, ')
          ..write('archivedAt: $archivedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DealsTable extends Deals with TableInfo<$DealsTable, Deal> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DealsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dealerIdMeta = const VerificationMeta(
    'dealerId',
  );
  @override
  late final GeneratedColumn<String> dealerId = GeneratedColumn<String>(
    'dealer_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dealNumberMeta = const VerificationMeta(
    'dealNumber',
  );
  @override
  late final GeneratedColumn<String> dealNumber = GeneratedColumn<String>(
    'deal_number',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _devicePrefixMeta = const VerificationMeta(
    'devicePrefix',
  );
  @override
  late final GeneratedColumn<String> devicePrefix = GeneratedColumn<String>(
    'device_prefix',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _localSequenceMeta = const VerificationMeta(
    'localSequence',
  );
  @override
  late final GeneratedColumn<int> localSequence = GeneratedColumn<int>(
    'local_sequence',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isReversedMeta = const VerificationMeta(
    'isReversed',
  );
  @override
  late final GeneratedColumn<bool> isReversed = GeneratedColumn<bool>(
    'is_reversed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_reversed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _reversalReasonMeta = const VerificationMeta(
    'reversalReason',
  );
  @override
  late final GeneratedColumn<String> reversalReason = GeneratedColumn<String>(
    'reversal_reason',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _reversalDealIdMeta = const VerificationMeta(
    'reversalDealId',
  );
  @override
  late final GeneratedColumn<String> reversalDealId = GeneratedColumn<String>(
    'reversal_deal_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _closedAtMeta = const VerificationMeta(
    'closedAt',
  );
  @override
  late final GeneratedColumn<DateTime> closedAt = GeneratedColumn<DateTime>(
    'closed_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    dealerId,
    dealNumber,
    devicePrefix,
    localSequence,
    status,
    isReversed,
    reversalReason,
    reversalDealId,
    createdAt,
    updatedAt,
    closedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'deals';
  @override
  VerificationContext validateIntegrity(
    Insertable<Deal> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('dealer_id')) {
      context.handle(
        _dealerIdMeta,
        dealerId.isAcceptableOrUnknown(data['dealer_id']!, _dealerIdMeta),
      );
    } else if (isInserting) {
      context.missing(_dealerIdMeta);
    }
    if (data.containsKey('deal_number')) {
      context.handle(
        _dealNumberMeta,
        dealNumber.isAcceptableOrUnknown(data['deal_number']!, _dealNumberMeta),
      );
    } else if (isInserting) {
      context.missing(_dealNumberMeta);
    }
    if (data.containsKey('device_prefix')) {
      context.handle(
        _devicePrefixMeta,
        devicePrefix.isAcceptableOrUnknown(
          data['device_prefix']!,
          _devicePrefixMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_devicePrefixMeta);
    }
    if (data.containsKey('local_sequence')) {
      context.handle(
        _localSequenceMeta,
        localSequence.isAcceptableOrUnknown(
          data['local_sequence']!,
          _localSequenceMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_localSequenceMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('is_reversed')) {
      context.handle(
        _isReversedMeta,
        isReversed.isAcceptableOrUnknown(data['is_reversed']!, _isReversedMeta),
      );
    }
    if (data.containsKey('reversal_reason')) {
      context.handle(
        _reversalReasonMeta,
        reversalReason.isAcceptableOrUnknown(
          data['reversal_reason']!,
          _reversalReasonMeta,
        ),
      );
    }
    if (data.containsKey('reversal_deal_id')) {
      context.handle(
        _reversalDealIdMeta,
        reversalDealId.isAcceptableOrUnknown(
          data['reversal_deal_id']!,
          _reversalDealIdMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('closed_at')) {
      context.handle(
        _closedAtMeta,
        closedAt.isAcceptableOrUnknown(data['closed_at']!, _closedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Deal map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Deal(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      dealerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dealer_id'],
      )!,
      dealNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}deal_number'],
      )!,
      devicePrefix: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_prefix'],
      )!,
      localSequence: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}local_sequence'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      isReversed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_reversed'],
      )!,
      reversalReason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reversal_reason'],
      ),
      reversalDealId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reversal_deal_id'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      closedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}closed_at'],
      ),
    );
  }

  @override
  $DealsTable createAlias(String alias) {
    return $DealsTable(attachedDatabase, alias);
  }
}

class Deal extends DataClass implements Insertable<Deal> {
  final String id;
  final String dealerId;
  final String dealNumber;
  final String devicePrefix;
  final int localSequence;
  final String status;
  final bool isReversed;
  final String? reversalReason;
  final String? reversalDealId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? closedAt;
  const Deal({
    required this.id,
    required this.dealerId,
    required this.dealNumber,
    required this.devicePrefix,
    required this.localSequence,
    required this.status,
    required this.isReversed,
    this.reversalReason,
    this.reversalDealId,
    required this.createdAt,
    required this.updatedAt,
    this.closedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['dealer_id'] = Variable<String>(dealerId);
    map['deal_number'] = Variable<String>(dealNumber);
    map['device_prefix'] = Variable<String>(devicePrefix);
    map['local_sequence'] = Variable<int>(localSequence);
    map['status'] = Variable<String>(status);
    map['is_reversed'] = Variable<bool>(isReversed);
    if (!nullToAbsent || reversalReason != null) {
      map['reversal_reason'] = Variable<String>(reversalReason);
    }
    if (!nullToAbsent || reversalDealId != null) {
      map['reversal_deal_id'] = Variable<String>(reversalDealId);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || closedAt != null) {
      map['closed_at'] = Variable<DateTime>(closedAt);
    }
    return map;
  }

  DealsCompanion toCompanion(bool nullToAbsent) {
    return DealsCompanion(
      id: Value(id),
      dealerId: Value(dealerId),
      dealNumber: Value(dealNumber),
      devicePrefix: Value(devicePrefix),
      localSequence: Value(localSequence),
      status: Value(status),
      isReversed: Value(isReversed),
      reversalReason: reversalReason == null && nullToAbsent
          ? const Value.absent()
          : Value(reversalReason),
      reversalDealId: reversalDealId == null && nullToAbsent
          ? const Value.absent()
          : Value(reversalDealId),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      closedAt: closedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(closedAt),
    );
  }

  factory Deal.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Deal(
      id: serializer.fromJson<String>(json['id']),
      dealerId: serializer.fromJson<String>(json['dealerId']),
      dealNumber: serializer.fromJson<String>(json['dealNumber']),
      devicePrefix: serializer.fromJson<String>(json['devicePrefix']),
      localSequence: serializer.fromJson<int>(json['localSequence']),
      status: serializer.fromJson<String>(json['status']),
      isReversed: serializer.fromJson<bool>(json['isReversed']),
      reversalReason: serializer.fromJson<String?>(json['reversalReason']),
      reversalDealId: serializer.fromJson<String?>(json['reversalDealId']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      closedAt: serializer.fromJson<DateTime?>(json['closedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'dealerId': serializer.toJson<String>(dealerId),
      'dealNumber': serializer.toJson<String>(dealNumber),
      'devicePrefix': serializer.toJson<String>(devicePrefix),
      'localSequence': serializer.toJson<int>(localSequence),
      'status': serializer.toJson<String>(status),
      'isReversed': serializer.toJson<bool>(isReversed),
      'reversalReason': serializer.toJson<String?>(reversalReason),
      'reversalDealId': serializer.toJson<String?>(reversalDealId),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'closedAt': serializer.toJson<DateTime?>(closedAt),
    };
  }

  Deal copyWith({
    String? id,
    String? dealerId,
    String? dealNumber,
    String? devicePrefix,
    int? localSequence,
    String? status,
    bool? isReversed,
    Value<String?> reversalReason = const Value.absent(),
    Value<String?> reversalDealId = const Value.absent(),
    DateTime? createdAt,
    DateTime? updatedAt,
    Value<DateTime?> closedAt = const Value.absent(),
  }) => Deal(
    id: id ?? this.id,
    dealerId: dealerId ?? this.dealerId,
    dealNumber: dealNumber ?? this.dealNumber,
    devicePrefix: devicePrefix ?? this.devicePrefix,
    localSequence: localSequence ?? this.localSequence,
    status: status ?? this.status,
    isReversed: isReversed ?? this.isReversed,
    reversalReason: reversalReason.present
        ? reversalReason.value
        : this.reversalReason,
    reversalDealId: reversalDealId.present
        ? reversalDealId.value
        : this.reversalDealId,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    closedAt: closedAt.present ? closedAt.value : this.closedAt,
  );
  Deal copyWithCompanion(DealsCompanion data) {
    return Deal(
      id: data.id.present ? data.id.value : this.id,
      dealerId: data.dealerId.present ? data.dealerId.value : this.dealerId,
      dealNumber: data.dealNumber.present
          ? data.dealNumber.value
          : this.dealNumber,
      devicePrefix: data.devicePrefix.present
          ? data.devicePrefix.value
          : this.devicePrefix,
      localSequence: data.localSequence.present
          ? data.localSequence.value
          : this.localSequence,
      status: data.status.present ? data.status.value : this.status,
      isReversed: data.isReversed.present
          ? data.isReversed.value
          : this.isReversed,
      reversalReason: data.reversalReason.present
          ? data.reversalReason.value
          : this.reversalReason,
      reversalDealId: data.reversalDealId.present
          ? data.reversalDealId.value
          : this.reversalDealId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      closedAt: data.closedAt.present ? data.closedAt.value : this.closedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Deal(')
          ..write('id: $id, ')
          ..write('dealerId: $dealerId, ')
          ..write('dealNumber: $dealNumber, ')
          ..write('devicePrefix: $devicePrefix, ')
          ..write('localSequence: $localSequence, ')
          ..write('status: $status, ')
          ..write('isReversed: $isReversed, ')
          ..write('reversalReason: $reversalReason, ')
          ..write('reversalDealId: $reversalDealId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('closedAt: $closedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    dealerId,
    dealNumber,
    devicePrefix,
    localSequence,
    status,
    isReversed,
    reversalReason,
    reversalDealId,
    createdAt,
    updatedAt,
    closedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Deal &&
          other.id == this.id &&
          other.dealerId == this.dealerId &&
          other.dealNumber == this.dealNumber &&
          other.devicePrefix == this.devicePrefix &&
          other.localSequence == this.localSequence &&
          other.status == this.status &&
          other.isReversed == this.isReversed &&
          other.reversalReason == this.reversalReason &&
          other.reversalDealId == this.reversalDealId &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.closedAt == this.closedAt);
}

class DealsCompanion extends UpdateCompanion<Deal> {
  final Value<String> id;
  final Value<String> dealerId;
  final Value<String> dealNumber;
  final Value<String> devicePrefix;
  final Value<int> localSequence;
  final Value<String> status;
  final Value<bool> isReversed;
  final Value<String?> reversalReason;
  final Value<String?> reversalDealId;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<DateTime?> closedAt;
  final Value<int> rowid;
  const DealsCompanion({
    this.id = const Value.absent(),
    this.dealerId = const Value.absent(),
    this.dealNumber = const Value.absent(),
    this.devicePrefix = const Value.absent(),
    this.localSequence = const Value.absent(),
    this.status = const Value.absent(),
    this.isReversed = const Value.absent(),
    this.reversalReason = const Value.absent(),
    this.reversalDealId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.closedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DealsCompanion.insert({
    required String id,
    required String dealerId,
    required String dealNumber,
    required String devicePrefix,
    required int localSequence,
    required String status,
    this.isReversed = const Value.absent(),
    this.reversalReason = const Value.absent(),
    this.reversalDealId = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.closedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       dealerId = Value(dealerId),
       dealNumber = Value(dealNumber),
       devicePrefix = Value(devicePrefix),
       localSequence = Value(localSequence),
       status = Value(status),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<Deal> custom({
    Expression<String>? id,
    Expression<String>? dealerId,
    Expression<String>? dealNumber,
    Expression<String>? devicePrefix,
    Expression<int>? localSequence,
    Expression<String>? status,
    Expression<bool>? isReversed,
    Expression<String>? reversalReason,
    Expression<String>? reversalDealId,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? closedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (dealerId != null) 'dealer_id': dealerId,
      if (dealNumber != null) 'deal_number': dealNumber,
      if (devicePrefix != null) 'device_prefix': devicePrefix,
      if (localSequence != null) 'local_sequence': localSequence,
      if (status != null) 'status': status,
      if (isReversed != null) 'is_reversed': isReversed,
      if (reversalReason != null) 'reversal_reason': reversalReason,
      if (reversalDealId != null) 'reversal_deal_id': reversalDealId,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (closedAt != null) 'closed_at': closedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DealsCompanion copyWith({
    Value<String>? id,
    Value<String>? dealerId,
    Value<String>? dealNumber,
    Value<String>? devicePrefix,
    Value<int>? localSequence,
    Value<String>? status,
    Value<bool>? isReversed,
    Value<String?>? reversalReason,
    Value<String?>? reversalDealId,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<DateTime?>? closedAt,
    Value<int>? rowid,
  }) {
    return DealsCompanion(
      id: id ?? this.id,
      dealerId: dealerId ?? this.dealerId,
      dealNumber: dealNumber ?? this.dealNumber,
      devicePrefix: devicePrefix ?? this.devicePrefix,
      localSequence: localSequence ?? this.localSequence,
      status: status ?? this.status,
      isReversed: isReversed ?? this.isReversed,
      reversalReason: reversalReason ?? this.reversalReason,
      reversalDealId: reversalDealId ?? this.reversalDealId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      closedAt: closedAt ?? this.closedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (dealerId.present) {
      map['dealer_id'] = Variable<String>(dealerId.value);
    }
    if (dealNumber.present) {
      map['deal_number'] = Variable<String>(dealNumber.value);
    }
    if (devicePrefix.present) {
      map['device_prefix'] = Variable<String>(devicePrefix.value);
    }
    if (localSequence.present) {
      map['local_sequence'] = Variable<int>(localSequence.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (isReversed.present) {
      map['is_reversed'] = Variable<bool>(isReversed.value);
    }
    if (reversalReason.present) {
      map['reversal_reason'] = Variable<String>(reversalReason.value);
    }
    if (reversalDealId.present) {
      map['reversal_deal_id'] = Variable<String>(reversalDealId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (closedAt.present) {
      map['closed_at'] = Variable<DateTime>(closedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DealsCompanion(')
          ..write('id: $id, ')
          ..write('dealerId: $dealerId, ')
          ..write('dealNumber: $dealNumber, ')
          ..write('devicePrefix: $devicePrefix, ')
          ..write('localSequence: $localSequence, ')
          ..write('status: $status, ')
          ..write('isReversed: $isReversed, ')
          ..write('reversalReason: $reversalReason, ')
          ..write('reversalDealId: $reversalDealId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('closedAt: $closedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PurchasesTable extends Purchases
    with TableInfo<$PurchasesTable, Purchase> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PurchasesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _operationIdMeta = const VerificationMeta(
    'operationId',
  );
  @override
  late final GeneratedColumn<String> operationId = GeneratedColumn<String>(
    'operation_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dealIdMeta = const VerificationMeta('dealId');
  @override
  late final GeneratedColumn<String> dealId = GeneratedColumn<String>(
    'deal_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES deals (id)',
    ),
  );
  static const VerificationMeta _supplierPartyIdMeta = const VerificationMeta(
    'supplierPartyId',
  );
  @override
  late final GeneratedColumn<String> supplierPartyId = GeneratedColumn<String>(
    'supplier_party_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES parties (id)',
    ),
  );
  static const VerificationMeta _truckIdMeta = const VerificationMeta(
    'truckId',
  );
  @override
  late final GeneratedColumn<String> truckId = GeneratedColumn<String>(
    'truck_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES trucks (id)',
    ),
  );
  static const VerificationMeta _driverIdMeta = const VerificationMeta(
    'driverId',
  );
  @override
  late final GeneratedColumn<String> driverId = GeneratedColumn<String>(
    'driver_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES drivers (id)',
    ),
  );
  static const VerificationMeta _purchaseDateMeta = const VerificationMeta(
    'purchaseDate',
  );
  @override
  late final GeneratedColumn<String> purchaseDate = GeneratedColumn<String>(
    'purchase_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _purchasedWeightKgMeta = const VerificationMeta(
    'purchasedWeightKg',
  );
  @override
  late final GeneratedColumn<int> purchasedWeightKg = GeneratedColumn<int>(
    'purchased_weight_kg',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ratePaisaPerMtMeta = const VerificationMeta(
    'ratePaisaPerMt',
  );
  @override
  late final GeneratedColumn<int> ratePaisaPerMt = GeneratedColumn<int>(
    'rate_paisa_per_mt',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _totalAmountPaisaMeta = const VerificationMeta(
    'totalAmountPaisa',
  );
  @override
  late final GeneratedColumn<int> totalAmountPaisa = GeneratedColumn<int>(
    'total_amount_paisa',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _mineNameMeta = const VerificationMeta(
    'mineName',
  );
  @override
  late final GeneratedColumn<String> mineName = GeneratedColumn<String>(
    'mine_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _stagedExpensesJsonMeta =
      const VerificationMeta('stagedExpensesJson');
  @override
  late final GeneratedColumn<String> stagedExpensesJson =
      GeneratedColumn<String>(
        'staged_expenses_json',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    operationId,
    dealId,
    supplierPartyId,
    truckId,
    driverId,
    purchaseDate,
    purchasedWeightKg,
    ratePaisaPerMt,
    totalAmountPaisa,
    mineName,
    stagedExpensesJson,
    status,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'purchases';
  @override
  VerificationContext validateIntegrity(
    Insertable<Purchase> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('operation_id')) {
      context.handle(
        _operationIdMeta,
        operationId.isAcceptableOrUnknown(
          data['operation_id']!,
          _operationIdMeta,
        ),
      );
    }
    if (data.containsKey('deal_id')) {
      context.handle(
        _dealIdMeta,
        dealId.isAcceptableOrUnknown(data['deal_id']!, _dealIdMeta),
      );
    } else if (isInserting) {
      context.missing(_dealIdMeta);
    }
    if (data.containsKey('supplier_party_id')) {
      context.handle(
        _supplierPartyIdMeta,
        supplierPartyId.isAcceptableOrUnknown(
          data['supplier_party_id']!,
          _supplierPartyIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_supplierPartyIdMeta);
    }
    if (data.containsKey('truck_id')) {
      context.handle(
        _truckIdMeta,
        truckId.isAcceptableOrUnknown(data['truck_id']!, _truckIdMeta),
      );
    }
    if (data.containsKey('driver_id')) {
      context.handle(
        _driverIdMeta,
        driverId.isAcceptableOrUnknown(data['driver_id']!, _driverIdMeta),
      );
    }
    if (data.containsKey('purchase_date')) {
      context.handle(
        _purchaseDateMeta,
        purchaseDate.isAcceptableOrUnknown(
          data['purchase_date']!,
          _purchaseDateMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_purchaseDateMeta);
    }
    if (data.containsKey('purchased_weight_kg')) {
      context.handle(
        _purchasedWeightKgMeta,
        purchasedWeightKg.isAcceptableOrUnknown(
          data['purchased_weight_kg']!,
          _purchasedWeightKgMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_purchasedWeightKgMeta);
    }
    if (data.containsKey('rate_paisa_per_mt')) {
      context.handle(
        _ratePaisaPerMtMeta,
        ratePaisaPerMt.isAcceptableOrUnknown(
          data['rate_paisa_per_mt']!,
          _ratePaisaPerMtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_ratePaisaPerMtMeta);
    }
    if (data.containsKey('total_amount_paisa')) {
      context.handle(
        _totalAmountPaisaMeta,
        totalAmountPaisa.isAcceptableOrUnknown(
          data['total_amount_paisa']!,
          _totalAmountPaisaMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_totalAmountPaisaMeta);
    }
    if (data.containsKey('mine_name')) {
      context.handle(
        _mineNameMeta,
        mineName.isAcceptableOrUnknown(data['mine_name']!, _mineNameMeta),
      );
    }
    if (data.containsKey('staged_expenses_json')) {
      context.handle(
        _stagedExpensesJsonMeta,
        stagedExpensesJson.isAcceptableOrUnknown(
          data['staged_expenses_json']!,
          _stagedExpensesJsonMeta,
        ),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Purchase map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Purchase(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      operationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}operation_id'],
      ),
      dealId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}deal_id'],
      )!,
      supplierPartyId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}supplier_party_id'],
      )!,
      truckId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}truck_id'],
      ),
      driverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}driver_id'],
      ),
      purchaseDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}purchase_date'],
      )!,
      purchasedWeightKg: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}purchased_weight_kg'],
      )!,
      ratePaisaPerMt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rate_paisa_per_mt'],
      )!,
      totalAmountPaisa: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total_amount_paisa'],
      )!,
      mineName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mine_name'],
      ),
      stagedExpensesJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}staged_expenses_json'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $PurchasesTable createAlias(String alias) {
    return $PurchasesTable(attachedDatabase, alias);
  }
}

class Purchase extends DataClass implements Insertable<Purchase> {
  final String id;
  final String? operationId;
  final String dealId;
  final String supplierPartyId;
  final String? truckId;
  final String? driverId;
  final String purchaseDate;
  final int purchasedWeightKg;
  final int ratePaisaPerMt;
  final int totalAmountPaisa;
  final String? mineName;
  final String? stagedExpensesJson;
  final String status;
  final DateTime createdAt;
  const Purchase({
    required this.id,
    this.operationId,
    required this.dealId,
    required this.supplierPartyId,
    this.truckId,
    this.driverId,
    required this.purchaseDate,
    required this.purchasedWeightKg,
    required this.ratePaisaPerMt,
    required this.totalAmountPaisa,
    this.mineName,
    this.stagedExpensesJson,
    required this.status,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || operationId != null) {
      map['operation_id'] = Variable<String>(operationId);
    }
    map['deal_id'] = Variable<String>(dealId);
    map['supplier_party_id'] = Variable<String>(supplierPartyId);
    if (!nullToAbsent || truckId != null) {
      map['truck_id'] = Variable<String>(truckId);
    }
    if (!nullToAbsent || driverId != null) {
      map['driver_id'] = Variable<String>(driverId);
    }
    map['purchase_date'] = Variable<String>(purchaseDate);
    map['purchased_weight_kg'] = Variable<int>(purchasedWeightKg);
    map['rate_paisa_per_mt'] = Variable<int>(ratePaisaPerMt);
    map['total_amount_paisa'] = Variable<int>(totalAmountPaisa);
    if (!nullToAbsent || mineName != null) {
      map['mine_name'] = Variable<String>(mineName);
    }
    if (!nullToAbsent || stagedExpensesJson != null) {
      map['staged_expenses_json'] = Variable<String>(stagedExpensesJson);
    }
    map['status'] = Variable<String>(status);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  PurchasesCompanion toCompanion(bool nullToAbsent) {
    return PurchasesCompanion(
      id: Value(id),
      operationId: operationId == null && nullToAbsent
          ? const Value.absent()
          : Value(operationId),
      dealId: Value(dealId),
      supplierPartyId: Value(supplierPartyId),
      truckId: truckId == null && nullToAbsent
          ? const Value.absent()
          : Value(truckId),
      driverId: driverId == null && nullToAbsent
          ? const Value.absent()
          : Value(driverId),
      purchaseDate: Value(purchaseDate),
      purchasedWeightKg: Value(purchasedWeightKg),
      ratePaisaPerMt: Value(ratePaisaPerMt),
      totalAmountPaisa: Value(totalAmountPaisa),
      mineName: mineName == null && nullToAbsent
          ? const Value.absent()
          : Value(mineName),
      stagedExpensesJson: stagedExpensesJson == null && nullToAbsent
          ? const Value.absent()
          : Value(stagedExpensesJson),
      status: Value(status),
      createdAt: Value(createdAt),
    );
  }

  factory Purchase.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Purchase(
      id: serializer.fromJson<String>(json['id']),
      operationId: serializer.fromJson<String?>(json['operationId']),
      dealId: serializer.fromJson<String>(json['dealId']),
      supplierPartyId: serializer.fromJson<String>(json['supplierPartyId']),
      truckId: serializer.fromJson<String?>(json['truckId']),
      driverId: serializer.fromJson<String?>(json['driverId']),
      purchaseDate: serializer.fromJson<String>(json['purchaseDate']),
      purchasedWeightKg: serializer.fromJson<int>(json['purchasedWeightKg']),
      ratePaisaPerMt: serializer.fromJson<int>(json['ratePaisaPerMt']),
      totalAmountPaisa: serializer.fromJson<int>(json['totalAmountPaisa']),
      mineName: serializer.fromJson<String?>(json['mineName']),
      stagedExpensesJson: serializer.fromJson<String?>(
        json['stagedExpensesJson'],
      ),
      status: serializer.fromJson<String>(json['status']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'operationId': serializer.toJson<String?>(operationId),
      'dealId': serializer.toJson<String>(dealId),
      'supplierPartyId': serializer.toJson<String>(supplierPartyId),
      'truckId': serializer.toJson<String?>(truckId),
      'driverId': serializer.toJson<String?>(driverId),
      'purchaseDate': serializer.toJson<String>(purchaseDate),
      'purchasedWeightKg': serializer.toJson<int>(purchasedWeightKg),
      'ratePaisaPerMt': serializer.toJson<int>(ratePaisaPerMt),
      'totalAmountPaisa': serializer.toJson<int>(totalAmountPaisa),
      'mineName': serializer.toJson<String?>(mineName),
      'stagedExpensesJson': serializer.toJson<String?>(stagedExpensesJson),
      'status': serializer.toJson<String>(status),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  Purchase copyWith({
    String? id,
    Value<String?> operationId = const Value.absent(),
    String? dealId,
    String? supplierPartyId,
    Value<String?> truckId = const Value.absent(),
    Value<String?> driverId = const Value.absent(),
    String? purchaseDate,
    int? purchasedWeightKg,
    int? ratePaisaPerMt,
    int? totalAmountPaisa,
    Value<String?> mineName = const Value.absent(),
    Value<String?> stagedExpensesJson = const Value.absent(),
    String? status,
    DateTime? createdAt,
  }) => Purchase(
    id: id ?? this.id,
    operationId: operationId.present ? operationId.value : this.operationId,
    dealId: dealId ?? this.dealId,
    supplierPartyId: supplierPartyId ?? this.supplierPartyId,
    truckId: truckId.present ? truckId.value : this.truckId,
    driverId: driverId.present ? driverId.value : this.driverId,
    purchaseDate: purchaseDate ?? this.purchaseDate,
    purchasedWeightKg: purchasedWeightKg ?? this.purchasedWeightKg,
    ratePaisaPerMt: ratePaisaPerMt ?? this.ratePaisaPerMt,
    totalAmountPaisa: totalAmountPaisa ?? this.totalAmountPaisa,
    mineName: mineName.present ? mineName.value : this.mineName,
    stagedExpensesJson: stagedExpensesJson.present
        ? stagedExpensesJson.value
        : this.stagedExpensesJson,
    status: status ?? this.status,
    createdAt: createdAt ?? this.createdAt,
  );
  Purchase copyWithCompanion(PurchasesCompanion data) {
    return Purchase(
      id: data.id.present ? data.id.value : this.id,
      operationId: data.operationId.present
          ? data.operationId.value
          : this.operationId,
      dealId: data.dealId.present ? data.dealId.value : this.dealId,
      supplierPartyId: data.supplierPartyId.present
          ? data.supplierPartyId.value
          : this.supplierPartyId,
      truckId: data.truckId.present ? data.truckId.value : this.truckId,
      driverId: data.driverId.present ? data.driverId.value : this.driverId,
      purchaseDate: data.purchaseDate.present
          ? data.purchaseDate.value
          : this.purchaseDate,
      purchasedWeightKg: data.purchasedWeightKg.present
          ? data.purchasedWeightKg.value
          : this.purchasedWeightKg,
      ratePaisaPerMt: data.ratePaisaPerMt.present
          ? data.ratePaisaPerMt.value
          : this.ratePaisaPerMt,
      totalAmountPaisa: data.totalAmountPaisa.present
          ? data.totalAmountPaisa.value
          : this.totalAmountPaisa,
      mineName: data.mineName.present ? data.mineName.value : this.mineName,
      stagedExpensesJson: data.stagedExpensesJson.present
          ? data.stagedExpensesJson.value
          : this.stagedExpensesJson,
      status: data.status.present ? data.status.value : this.status,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Purchase(')
          ..write('id: $id, ')
          ..write('operationId: $operationId, ')
          ..write('dealId: $dealId, ')
          ..write('supplierPartyId: $supplierPartyId, ')
          ..write('truckId: $truckId, ')
          ..write('driverId: $driverId, ')
          ..write('purchaseDate: $purchaseDate, ')
          ..write('purchasedWeightKg: $purchasedWeightKg, ')
          ..write('ratePaisaPerMt: $ratePaisaPerMt, ')
          ..write('totalAmountPaisa: $totalAmountPaisa, ')
          ..write('mineName: $mineName, ')
          ..write('stagedExpensesJson: $stagedExpensesJson, ')
          ..write('status: $status, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    operationId,
    dealId,
    supplierPartyId,
    truckId,
    driverId,
    purchaseDate,
    purchasedWeightKg,
    ratePaisaPerMt,
    totalAmountPaisa,
    mineName,
    stagedExpensesJson,
    status,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Purchase &&
          other.id == this.id &&
          other.operationId == this.operationId &&
          other.dealId == this.dealId &&
          other.supplierPartyId == this.supplierPartyId &&
          other.truckId == this.truckId &&
          other.driverId == this.driverId &&
          other.purchaseDate == this.purchaseDate &&
          other.purchasedWeightKg == this.purchasedWeightKg &&
          other.ratePaisaPerMt == this.ratePaisaPerMt &&
          other.totalAmountPaisa == this.totalAmountPaisa &&
          other.mineName == this.mineName &&
          other.stagedExpensesJson == this.stagedExpensesJson &&
          other.status == this.status &&
          other.createdAt == this.createdAt);
}

class PurchasesCompanion extends UpdateCompanion<Purchase> {
  final Value<String> id;
  final Value<String?> operationId;
  final Value<String> dealId;
  final Value<String> supplierPartyId;
  final Value<String?> truckId;
  final Value<String?> driverId;
  final Value<String> purchaseDate;
  final Value<int> purchasedWeightKg;
  final Value<int> ratePaisaPerMt;
  final Value<int> totalAmountPaisa;
  final Value<String?> mineName;
  final Value<String?> stagedExpensesJson;
  final Value<String> status;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const PurchasesCompanion({
    this.id = const Value.absent(),
    this.operationId = const Value.absent(),
    this.dealId = const Value.absent(),
    this.supplierPartyId = const Value.absent(),
    this.truckId = const Value.absent(),
    this.driverId = const Value.absent(),
    this.purchaseDate = const Value.absent(),
    this.purchasedWeightKg = const Value.absent(),
    this.ratePaisaPerMt = const Value.absent(),
    this.totalAmountPaisa = const Value.absent(),
    this.mineName = const Value.absent(),
    this.stagedExpensesJson = const Value.absent(),
    this.status = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PurchasesCompanion.insert({
    required String id,
    this.operationId = const Value.absent(),
    required String dealId,
    required String supplierPartyId,
    this.truckId = const Value.absent(),
    this.driverId = const Value.absent(),
    required String purchaseDate,
    required int purchasedWeightKg,
    required int ratePaisaPerMt,
    required int totalAmountPaisa,
    this.mineName = const Value.absent(),
    this.stagedExpensesJson = const Value.absent(),
    required String status,
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       dealId = Value(dealId),
       supplierPartyId = Value(supplierPartyId),
       purchaseDate = Value(purchaseDate),
       purchasedWeightKg = Value(purchasedWeightKg),
       ratePaisaPerMt = Value(ratePaisaPerMt),
       totalAmountPaisa = Value(totalAmountPaisa),
       status = Value(status),
       createdAt = Value(createdAt);
  static Insertable<Purchase> custom({
    Expression<String>? id,
    Expression<String>? operationId,
    Expression<String>? dealId,
    Expression<String>? supplierPartyId,
    Expression<String>? truckId,
    Expression<String>? driverId,
    Expression<String>? purchaseDate,
    Expression<int>? purchasedWeightKg,
    Expression<int>? ratePaisaPerMt,
    Expression<int>? totalAmountPaisa,
    Expression<String>? mineName,
    Expression<String>? stagedExpensesJson,
    Expression<String>? status,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (operationId != null) 'operation_id': operationId,
      if (dealId != null) 'deal_id': dealId,
      if (supplierPartyId != null) 'supplier_party_id': supplierPartyId,
      if (truckId != null) 'truck_id': truckId,
      if (driverId != null) 'driver_id': driverId,
      if (purchaseDate != null) 'purchase_date': purchaseDate,
      if (purchasedWeightKg != null) 'purchased_weight_kg': purchasedWeightKg,
      if (ratePaisaPerMt != null) 'rate_paisa_per_mt': ratePaisaPerMt,
      if (totalAmountPaisa != null) 'total_amount_paisa': totalAmountPaisa,
      if (mineName != null) 'mine_name': mineName,
      if (stagedExpensesJson != null)
        'staged_expenses_json': stagedExpensesJson,
      if (status != null) 'status': status,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PurchasesCompanion copyWith({
    Value<String>? id,
    Value<String?>? operationId,
    Value<String>? dealId,
    Value<String>? supplierPartyId,
    Value<String?>? truckId,
    Value<String?>? driverId,
    Value<String>? purchaseDate,
    Value<int>? purchasedWeightKg,
    Value<int>? ratePaisaPerMt,
    Value<int>? totalAmountPaisa,
    Value<String?>? mineName,
    Value<String?>? stagedExpensesJson,
    Value<String>? status,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return PurchasesCompanion(
      id: id ?? this.id,
      operationId: operationId ?? this.operationId,
      dealId: dealId ?? this.dealId,
      supplierPartyId: supplierPartyId ?? this.supplierPartyId,
      truckId: truckId ?? this.truckId,
      driverId: driverId ?? this.driverId,
      purchaseDate: purchaseDate ?? this.purchaseDate,
      purchasedWeightKg: purchasedWeightKg ?? this.purchasedWeightKg,
      ratePaisaPerMt: ratePaisaPerMt ?? this.ratePaisaPerMt,
      totalAmountPaisa: totalAmountPaisa ?? this.totalAmountPaisa,
      mineName: mineName ?? this.mineName,
      stagedExpensesJson: stagedExpensesJson ?? this.stagedExpensesJson,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (operationId.present) {
      map['operation_id'] = Variable<String>(operationId.value);
    }
    if (dealId.present) {
      map['deal_id'] = Variable<String>(dealId.value);
    }
    if (supplierPartyId.present) {
      map['supplier_party_id'] = Variable<String>(supplierPartyId.value);
    }
    if (truckId.present) {
      map['truck_id'] = Variable<String>(truckId.value);
    }
    if (driverId.present) {
      map['driver_id'] = Variable<String>(driverId.value);
    }
    if (purchaseDate.present) {
      map['purchase_date'] = Variable<String>(purchaseDate.value);
    }
    if (purchasedWeightKg.present) {
      map['purchased_weight_kg'] = Variable<int>(purchasedWeightKg.value);
    }
    if (ratePaisaPerMt.present) {
      map['rate_paisa_per_mt'] = Variable<int>(ratePaisaPerMt.value);
    }
    if (totalAmountPaisa.present) {
      map['total_amount_paisa'] = Variable<int>(totalAmountPaisa.value);
    }
    if (mineName.present) {
      map['mine_name'] = Variable<String>(mineName.value);
    }
    if (stagedExpensesJson.present) {
      map['staged_expenses_json'] = Variable<String>(stagedExpensesJson.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PurchasesCompanion(')
          ..write('id: $id, ')
          ..write('operationId: $operationId, ')
          ..write('dealId: $dealId, ')
          ..write('supplierPartyId: $supplierPartyId, ')
          ..write('truckId: $truckId, ')
          ..write('driverId: $driverId, ')
          ..write('purchaseDate: $purchaseDate, ')
          ..write('purchasedWeightKg: $purchasedWeightKg, ')
          ..write('ratePaisaPerMt: $ratePaisaPerMt, ')
          ..write('totalAmountPaisa: $totalAmountPaisa, ')
          ..write('mineName: $mineName, ')
          ..write('stagedExpensesJson: $stagedExpensesJson, ')
          ..write('status: $status, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SalesTable extends Sales with TableInfo<$SalesTable, Sale> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SalesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _operationIdMeta = const VerificationMeta(
    'operationId',
  );
  @override
  late final GeneratedColumn<String> operationId = GeneratedColumn<String>(
    'operation_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dealIdMeta = const VerificationMeta('dealId');
  @override
  late final GeneratedColumn<String> dealId = GeneratedColumn<String>(
    'deal_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES deals (id)',
    ),
  );
  static const VerificationMeta _customerPartyIdMeta = const VerificationMeta(
    'customerPartyId',
  );
  @override
  late final GeneratedColumn<String> customerPartyId = GeneratedColumn<String>(
    'customer_party_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES parties (id)',
    ),
  );
  static const VerificationMeta _saleDateMeta = const VerificationMeta(
    'saleDate',
  );
  @override
  late final GeneratedColumn<String> saleDate = GeneratedColumn<String>(
    'sale_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _soldWeightKgMeta = const VerificationMeta(
    'soldWeightKg',
  );
  @override
  late final GeneratedColumn<int> soldWeightKg = GeneratedColumn<int>(
    'sold_weight_kg',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ratePaisaPerMtMeta = const VerificationMeta(
    'ratePaisaPerMt',
  );
  @override
  late final GeneratedColumn<int> ratePaisaPerMt = GeneratedColumn<int>(
    'rate_paisa_per_mt',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _totalAmountPaisaMeta = const VerificationMeta(
    'totalAmountPaisa',
  );
  @override
  late final GeneratedColumn<int> totalAmountPaisa = GeneratedColumn<int>(
    'total_amount_paisa',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _mineNoMeta = const VerificationMeta('mineNo');
  @override
  late final GeneratedColumn<String> mineNo = GeneratedColumn<String>(
    'mine_no',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _paymentStatusMeta = const VerificationMeta(
    'paymentStatus',
  );
  @override
  late final GeneratedColumn<String> paymentStatus = GeneratedColumn<String>(
    'payment_status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    operationId,
    dealId,
    customerPartyId,
    saleDate,
    soldWeightKg,
    ratePaisaPerMt,
    totalAmountPaisa,
    mineNo,
    status,
    paymentStatus,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sales';
  @override
  VerificationContext validateIntegrity(
    Insertable<Sale> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('operation_id')) {
      context.handle(
        _operationIdMeta,
        operationId.isAcceptableOrUnknown(
          data['operation_id']!,
          _operationIdMeta,
        ),
      );
    }
    if (data.containsKey('deal_id')) {
      context.handle(
        _dealIdMeta,
        dealId.isAcceptableOrUnknown(data['deal_id']!, _dealIdMeta),
      );
    } else if (isInserting) {
      context.missing(_dealIdMeta);
    }
    if (data.containsKey('customer_party_id')) {
      context.handle(
        _customerPartyIdMeta,
        customerPartyId.isAcceptableOrUnknown(
          data['customer_party_id']!,
          _customerPartyIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_customerPartyIdMeta);
    }
    if (data.containsKey('sale_date')) {
      context.handle(
        _saleDateMeta,
        saleDate.isAcceptableOrUnknown(data['sale_date']!, _saleDateMeta),
      );
    } else if (isInserting) {
      context.missing(_saleDateMeta);
    }
    if (data.containsKey('sold_weight_kg')) {
      context.handle(
        _soldWeightKgMeta,
        soldWeightKg.isAcceptableOrUnknown(
          data['sold_weight_kg']!,
          _soldWeightKgMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_soldWeightKgMeta);
    }
    if (data.containsKey('rate_paisa_per_mt')) {
      context.handle(
        _ratePaisaPerMtMeta,
        ratePaisaPerMt.isAcceptableOrUnknown(
          data['rate_paisa_per_mt']!,
          _ratePaisaPerMtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_ratePaisaPerMtMeta);
    }
    if (data.containsKey('total_amount_paisa')) {
      context.handle(
        _totalAmountPaisaMeta,
        totalAmountPaisa.isAcceptableOrUnknown(
          data['total_amount_paisa']!,
          _totalAmountPaisaMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_totalAmountPaisaMeta);
    }
    if (data.containsKey('mine_no')) {
      context.handle(
        _mineNoMeta,
        mineNo.isAcceptableOrUnknown(data['mine_no']!, _mineNoMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('payment_status')) {
      context.handle(
        _paymentStatusMeta,
        paymentStatus.isAcceptableOrUnknown(
          data['payment_status']!,
          _paymentStatusMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_paymentStatusMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Sale map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Sale(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      operationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}operation_id'],
      ),
      dealId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}deal_id'],
      )!,
      customerPartyId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}customer_party_id'],
      )!,
      saleDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sale_date'],
      )!,
      soldWeightKg: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sold_weight_kg'],
      )!,
      ratePaisaPerMt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rate_paisa_per_mt'],
      )!,
      totalAmountPaisa: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total_amount_paisa'],
      )!,
      mineNo: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mine_no'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      paymentStatus: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payment_status'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $SalesTable createAlias(String alias) {
    return $SalesTable(attachedDatabase, alias);
  }
}

class Sale extends DataClass implements Insertable<Sale> {
  final String id;
  final String? operationId;
  final String dealId;
  final String customerPartyId;
  final String saleDate;
  final int soldWeightKg;
  final int ratePaisaPerMt;
  final int totalAmountPaisa;
  final String? mineNo;
  final String status;
  final String paymentStatus;
  final DateTime createdAt;
  const Sale({
    required this.id,
    this.operationId,
    required this.dealId,
    required this.customerPartyId,
    required this.saleDate,
    required this.soldWeightKg,
    required this.ratePaisaPerMt,
    required this.totalAmountPaisa,
    this.mineNo,
    required this.status,
    required this.paymentStatus,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || operationId != null) {
      map['operation_id'] = Variable<String>(operationId);
    }
    map['deal_id'] = Variable<String>(dealId);
    map['customer_party_id'] = Variable<String>(customerPartyId);
    map['sale_date'] = Variable<String>(saleDate);
    map['sold_weight_kg'] = Variable<int>(soldWeightKg);
    map['rate_paisa_per_mt'] = Variable<int>(ratePaisaPerMt);
    map['total_amount_paisa'] = Variable<int>(totalAmountPaisa);
    if (!nullToAbsent || mineNo != null) {
      map['mine_no'] = Variable<String>(mineNo);
    }
    map['status'] = Variable<String>(status);
    map['payment_status'] = Variable<String>(paymentStatus);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  SalesCompanion toCompanion(bool nullToAbsent) {
    return SalesCompanion(
      id: Value(id),
      operationId: operationId == null && nullToAbsent
          ? const Value.absent()
          : Value(operationId),
      dealId: Value(dealId),
      customerPartyId: Value(customerPartyId),
      saleDate: Value(saleDate),
      soldWeightKg: Value(soldWeightKg),
      ratePaisaPerMt: Value(ratePaisaPerMt),
      totalAmountPaisa: Value(totalAmountPaisa),
      mineNo: mineNo == null && nullToAbsent
          ? const Value.absent()
          : Value(mineNo),
      status: Value(status),
      paymentStatus: Value(paymentStatus),
      createdAt: Value(createdAt),
    );
  }

  factory Sale.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Sale(
      id: serializer.fromJson<String>(json['id']),
      operationId: serializer.fromJson<String?>(json['operationId']),
      dealId: serializer.fromJson<String>(json['dealId']),
      customerPartyId: serializer.fromJson<String>(json['customerPartyId']),
      saleDate: serializer.fromJson<String>(json['saleDate']),
      soldWeightKg: serializer.fromJson<int>(json['soldWeightKg']),
      ratePaisaPerMt: serializer.fromJson<int>(json['ratePaisaPerMt']),
      totalAmountPaisa: serializer.fromJson<int>(json['totalAmountPaisa']),
      mineNo: serializer.fromJson<String?>(json['mineNo']),
      status: serializer.fromJson<String>(json['status']),
      paymentStatus: serializer.fromJson<String>(json['paymentStatus']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'operationId': serializer.toJson<String?>(operationId),
      'dealId': serializer.toJson<String>(dealId),
      'customerPartyId': serializer.toJson<String>(customerPartyId),
      'saleDate': serializer.toJson<String>(saleDate),
      'soldWeightKg': serializer.toJson<int>(soldWeightKg),
      'ratePaisaPerMt': serializer.toJson<int>(ratePaisaPerMt),
      'totalAmountPaisa': serializer.toJson<int>(totalAmountPaisa),
      'mineNo': serializer.toJson<String?>(mineNo),
      'status': serializer.toJson<String>(status),
      'paymentStatus': serializer.toJson<String>(paymentStatus),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  Sale copyWith({
    String? id,
    Value<String?> operationId = const Value.absent(),
    String? dealId,
    String? customerPartyId,
    String? saleDate,
    int? soldWeightKg,
    int? ratePaisaPerMt,
    int? totalAmountPaisa,
    Value<String?> mineNo = const Value.absent(),
    String? status,
    String? paymentStatus,
    DateTime? createdAt,
  }) => Sale(
    id: id ?? this.id,
    operationId: operationId.present ? operationId.value : this.operationId,
    dealId: dealId ?? this.dealId,
    customerPartyId: customerPartyId ?? this.customerPartyId,
    saleDate: saleDate ?? this.saleDate,
    soldWeightKg: soldWeightKg ?? this.soldWeightKg,
    ratePaisaPerMt: ratePaisaPerMt ?? this.ratePaisaPerMt,
    totalAmountPaisa: totalAmountPaisa ?? this.totalAmountPaisa,
    mineNo: mineNo.present ? mineNo.value : this.mineNo,
    status: status ?? this.status,
    paymentStatus: paymentStatus ?? this.paymentStatus,
    createdAt: createdAt ?? this.createdAt,
  );
  Sale copyWithCompanion(SalesCompanion data) {
    return Sale(
      id: data.id.present ? data.id.value : this.id,
      operationId: data.operationId.present
          ? data.operationId.value
          : this.operationId,
      dealId: data.dealId.present ? data.dealId.value : this.dealId,
      customerPartyId: data.customerPartyId.present
          ? data.customerPartyId.value
          : this.customerPartyId,
      saleDate: data.saleDate.present ? data.saleDate.value : this.saleDate,
      soldWeightKg: data.soldWeightKg.present
          ? data.soldWeightKg.value
          : this.soldWeightKg,
      ratePaisaPerMt: data.ratePaisaPerMt.present
          ? data.ratePaisaPerMt.value
          : this.ratePaisaPerMt,
      totalAmountPaisa: data.totalAmountPaisa.present
          ? data.totalAmountPaisa.value
          : this.totalAmountPaisa,
      mineNo: data.mineNo.present ? data.mineNo.value : this.mineNo,
      status: data.status.present ? data.status.value : this.status,
      paymentStatus: data.paymentStatus.present
          ? data.paymentStatus.value
          : this.paymentStatus,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Sale(')
          ..write('id: $id, ')
          ..write('operationId: $operationId, ')
          ..write('dealId: $dealId, ')
          ..write('customerPartyId: $customerPartyId, ')
          ..write('saleDate: $saleDate, ')
          ..write('soldWeightKg: $soldWeightKg, ')
          ..write('ratePaisaPerMt: $ratePaisaPerMt, ')
          ..write('totalAmountPaisa: $totalAmountPaisa, ')
          ..write('mineNo: $mineNo, ')
          ..write('status: $status, ')
          ..write('paymentStatus: $paymentStatus, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    operationId,
    dealId,
    customerPartyId,
    saleDate,
    soldWeightKg,
    ratePaisaPerMt,
    totalAmountPaisa,
    mineNo,
    status,
    paymentStatus,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Sale &&
          other.id == this.id &&
          other.operationId == this.operationId &&
          other.dealId == this.dealId &&
          other.customerPartyId == this.customerPartyId &&
          other.saleDate == this.saleDate &&
          other.soldWeightKg == this.soldWeightKg &&
          other.ratePaisaPerMt == this.ratePaisaPerMt &&
          other.totalAmountPaisa == this.totalAmountPaisa &&
          other.mineNo == this.mineNo &&
          other.status == this.status &&
          other.paymentStatus == this.paymentStatus &&
          other.createdAt == this.createdAt);
}

class SalesCompanion extends UpdateCompanion<Sale> {
  final Value<String> id;
  final Value<String?> operationId;
  final Value<String> dealId;
  final Value<String> customerPartyId;
  final Value<String> saleDate;
  final Value<int> soldWeightKg;
  final Value<int> ratePaisaPerMt;
  final Value<int> totalAmountPaisa;
  final Value<String?> mineNo;
  final Value<String> status;
  final Value<String> paymentStatus;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const SalesCompanion({
    this.id = const Value.absent(),
    this.operationId = const Value.absent(),
    this.dealId = const Value.absent(),
    this.customerPartyId = const Value.absent(),
    this.saleDate = const Value.absent(),
    this.soldWeightKg = const Value.absent(),
    this.ratePaisaPerMt = const Value.absent(),
    this.totalAmountPaisa = const Value.absent(),
    this.mineNo = const Value.absent(),
    this.status = const Value.absent(),
    this.paymentStatus = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SalesCompanion.insert({
    required String id,
    this.operationId = const Value.absent(),
    required String dealId,
    required String customerPartyId,
    required String saleDate,
    required int soldWeightKg,
    required int ratePaisaPerMt,
    required int totalAmountPaisa,
    this.mineNo = const Value.absent(),
    required String status,
    required String paymentStatus,
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       dealId = Value(dealId),
       customerPartyId = Value(customerPartyId),
       saleDate = Value(saleDate),
       soldWeightKg = Value(soldWeightKg),
       ratePaisaPerMt = Value(ratePaisaPerMt),
       totalAmountPaisa = Value(totalAmountPaisa),
       status = Value(status),
       paymentStatus = Value(paymentStatus),
       createdAt = Value(createdAt);
  static Insertable<Sale> custom({
    Expression<String>? id,
    Expression<String>? operationId,
    Expression<String>? dealId,
    Expression<String>? customerPartyId,
    Expression<String>? saleDate,
    Expression<int>? soldWeightKg,
    Expression<int>? ratePaisaPerMt,
    Expression<int>? totalAmountPaisa,
    Expression<String>? mineNo,
    Expression<String>? status,
    Expression<String>? paymentStatus,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (operationId != null) 'operation_id': operationId,
      if (dealId != null) 'deal_id': dealId,
      if (customerPartyId != null) 'customer_party_id': customerPartyId,
      if (saleDate != null) 'sale_date': saleDate,
      if (soldWeightKg != null) 'sold_weight_kg': soldWeightKg,
      if (ratePaisaPerMt != null) 'rate_paisa_per_mt': ratePaisaPerMt,
      if (totalAmountPaisa != null) 'total_amount_paisa': totalAmountPaisa,
      if (mineNo != null) 'mine_no': mineNo,
      if (status != null) 'status': status,
      if (paymentStatus != null) 'payment_status': paymentStatus,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SalesCompanion copyWith({
    Value<String>? id,
    Value<String?>? operationId,
    Value<String>? dealId,
    Value<String>? customerPartyId,
    Value<String>? saleDate,
    Value<int>? soldWeightKg,
    Value<int>? ratePaisaPerMt,
    Value<int>? totalAmountPaisa,
    Value<String?>? mineNo,
    Value<String>? status,
    Value<String>? paymentStatus,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return SalesCompanion(
      id: id ?? this.id,
      operationId: operationId ?? this.operationId,
      dealId: dealId ?? this.dealId,
      customerPartyId: customerPartyId ?? this.customerPartyId,
      saleDate: saleDate ?? this.saleDate,
      soldWeightKg: soldWeightKg ?? this.soldWeightKg,
      ratePaisaPerMt: ratePaisaPerMt ?? this.ratePaisaPerMt,
      totalAmountPaisa: totalAmountPaisa ?? this.totalAmountPaisa,
      mineNo: mineNo ?? this.mineNo,
      status: status ?? this.status,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (operationId.present) {
      map['operation_id'] = Variable<String>(operationId.value);
    }
    if (dealId.present) {
      map['deal_id'] = Variable<String>(dealId.value);
    }
    if (customerPartyId.present) {
      map['customer_party_id'] = Variable<String>(customerPartyId.value);
    }
    if (saleDate.present) {
      map['sale_date'] = Variable<String>(saleDate.value);
    }
    if (soldWeightKg.present) {
      map['sold_weight_kg'] = Variable<int>(soldWeightKg.value);
    }
    if (ratePaisaPerMt.present) {
      map['rate_paisa_per_mt'] = Variable<int>(ratePaisaPerMt.value);
    }
    if (totalAmountPaisa.present) {
      map['total_amount_paisa'] = Variable<int>(totalAmountPaisa.value);
    }
    if (mineNo.present) {
      map['mine_no'] = Variable<String>(mineNo.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (paymentStatus.present) {
      map['payment_status'] = Variable<String>(paymentStatus.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SalesCompanion(')
          ..write('id: $id, ')
          ..write('operationId: $operationId, ')
          ..write('dealId: $dealId, ')
          ..write('customerPartyId: $customerPartyId, ')
          ..write('saleDate: $saleDate, ')
          ..write('soldWeightKg: $soldWeightKg, ')
          ..write('ratePaisaPerMt: $ratePaisaPerMt, ')
          ..write('totalAmountPaisa: $totalAmountPaisa, ')
          ..write('mineNo: $mineNo, ')
          ..write('status: $status, ')
          ..write('paymentStatus: $paymentStatus, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WeighmentsTable extends Weighments
    with TableInfo<$WeighmentsTable, Weighment> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WeighmentsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dealIdMeta = const VerificationMeta('dealId');
  @override
  late final GeneratedColumn<String> dealId = GeneratedColumn<String>(
    'deal_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES deals (id)',
    ),
  );
  static const VerificationMeta _grossWeightKgMeta = const VerificationMeta(
    'grossWeightKg',
  );
  @override
  late final GeneratedColumn<int> grossWeightKg = GeneratedColumn<int>(
    'gross_weight_kg',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _tareWeightKgMeta = const VerificationMeta(
    'tareWeightKg',
  );
  @override
  late final GeneratedColumn<int> tareWeightKg = GeneratedColumn<int>(
    'tare_weight_kg',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _netWeightKgMeta = const VerificationMeta(
    'netWeightKg',
  );
  @override
  late final GeneratedColumn<int> netWeightKg = GeneratedColumn<int>(
    'net_weight_kg',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _shortageKgMeta = const VerificationMeta(
    'shortageKg',
  );
  @override
  late final GeneratedColumn<int> shortageKg = GeneratedColumn<int>(
    'shortage_kg',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _weighmentDateMeta = const VerificationMeta(
    'weighmentDate',
  );
  @override
  late final GeneratedColumn<String> weighmentDate = GeneratedColumn<String>(
    'weighment_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _scaleNameMeta = const VerificationMeta(
    'scaleName',
  );
  @override
  late final GeneratedColumn<String> scaleName = GeneratedColumn<String>(
    'scale_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _slipNumberMeta = const VerificationMeta(
    'slipNumber',
  );
  @override
  late final GeneratedColumn<String> slipNumber = GeneratedColumn<String>(
    'slip_number',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    dealId,
    grossWeightKg,
    tareWeightKg,
    netWeightKg,
    shortageKg,
    weighmentDate,
    scaleName,
    slipNumber,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'weighments';
  @override
  VerificationContext validateIntegrity(
    Insertable<Weighment> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('deal_id')) {
      context.handle(
        _dealIdMeta,
        dealId.isAcceptableOrUnknown(data['deal_id']!, _dealIdMeta),
      );
    } else if (isInserting) {
      context.missing(_dealIdMeta);
    }
    if (data.containsKey('gross_weight_kg')) {
      context.handle(
        _grossWeightKgMeta,
        grossWeightKg.isAcceptableOrUnknown(
          data['gross_weight_kg']!,
          _grossWeightKgMeta,
        ),
      );
    }
    if (data.containsKey('tare_weight_kg')) {
      context.handle(
        _tareWeightKgMeta,
        tareWeightKg.isAcceptableOrUnknown(
          data['tare_weight_kg']!,
          _tareWeightKgMeta,
        ),
      );
    }
    if (data.containsKey('net_weight_kg')) {
      context.handle(
        _netWeightKgMeta,
        netWeightKg.isAcceptableOrUnknown(
          data['net_weight_kg']!,
          _netWeightKgMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_netWeightKgMeta);
    }
    if (data.containsKey('shortage_kg')) {
      context.handle(
        _shortageKgMeta,
        shortageKg.isAcceptableOrUnknown(data['shortage_kg']!, _shortageKgMeta),
      );
    }
    if (data.containsKey('weighment_date')) {
      context.handle(
        _weighmentDateMeta,
        weighmentDate.isAcceptableOrUnknown(
          data['weighment_date']!,
          _weighmentDateMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_weighmentDateMeta);
    }
    if (data.containsKey('scale_name')) {
      context.handle(
        _scaleNameMeta,
        scaleName.isAcceptableOrUnknown(data['scale_name']!, _scaleNameMeta),
      );
    }
    if (data.containsKey('slip_number')) {
      context.handle(
        _slipNumberMeta,
        slipNumber.isAcceptableOrUnknown(data['slip_number']!, _slipNumberMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Weighment map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Weighment(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      dealId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}deal_id'],
      )!,
      grossWeightKg: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}gross_weight_kg'],
      ),
      tareWeightKg: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}tare_weight_kg'],
      ),
      netWeightKg: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}net_weight_kg'],
      )!,
      shortageKg: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}shortage_kg'],
      )!,
      weighmentDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}weighment_date'],
      )!,
      scaleName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}scale_name'],
      ),
      slipNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}slip_number'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $WeighmentsTable createAlias(String alias) {
    return $WeighmentsTable(attachedDatabase, alias);
  }
}

class Weighment extends DataClass implements Insertable<Weighment> {
  final String id;
  final String dealId;
  final int? grossWeightKg;
  final int? tareWeightKg;
  final int netWeightKg;
  final int shortageKg;
  final String weighmentDate;
  final String? scaleName;
  final String? slipNumber;
  final DateTime createdAt;
  const Weighment({
    required this.id,
    required this.dealId,
    this.grossWeightKg,
    this.tareWeightKg,
    required this.netWeightKg,
    required this.shortageKg,
    required this.weighmentDate,
    this.scaleName,
    this.slipNumber,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['deal_id'] = Variable<String>(dealId);
    if (!nullToAbsent || grossWeightKg != null) {
      map['gross_weight_kg'] = Variable<int>(grossWeightKg);
    }
    if (!nullToAbsent || tareWeightKg != null) {
      map['tare_weight_kg'] = Variable<int>(tareWeightKg);
    }
    map['net_weight_kg'] = Variable<int>(netWeightKg);
    map['shortage_kg'] = Variable<int>(shortageKg);
    map['weighment_date'] = Variable<String>(weighmentDate);
    if (!nullToAbsent || scaleName != null) {
      map['scale_name'] = Variable<String>(scaleName);
    }
    if (!nullToAbsent || slipNumber != null) {
      map['slip_number'] = Variable<String>(slipNumber);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  WeighmentsCompanion toCompanion(bool nullToAbsent) {
    return WeighmentsCompanion(
      id: Value(id),
      dealId: Value(dealId),
      grossWeightKg: grossWeightKg == null && nullToAbsent
          ? const Value.absent()
          : Value(grossWeightKg),
      tareWeightKg: tareWeightKg == null && nullToAbsent
          ? const Value.absent()
          : Value(tareWeightKg),
      netWeightKg: Value(netWeightKg),
      shortageKg: Value(shortageKg),
      weighmentDate: Value(weighmentDate),
      scaleName: scaleName == null && nullToAbsent
          ? const Value.absent()
          : Value(scaleName),
      slipNumber: slipNumber == null && nullToAbsent
          ? const Value.absent()
          : Value(slipNumber),
      createdAt: Value(createdAt),
    );
  }

  factory Weighment.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Weighment(
      id: serializer.fromJson<String>(json['id']),
      dealId: serializer.fromJson<String>(json['dealId']),
      grossWeightKg: serializer.fromJson<int?>(json['grossWeightKg']),
      tareWeightKg: serializer.fromJson<int?>(json['tareWeightKg']),
      netWeightKg: serializer.fromJson<int>(json['netWeightKg']),
      shortageKg: serializer.fromJson<int>(json['shortageKg']),
      weighmentDate: serializer.fromJson<String>(json['weighmentDate']),
      scaleName: serializer.fromJson<String?>(json['scaleName']),
      slipNumber: serializer.fromJson<String?>(json['slipNumber']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'dealId': serializer.toJson<String>(dealId),
      'grossWeightKg': serializer.toJson<int?>(grossWeightKg),
      'tareWeightKg': serializer.toJson<int?>(tareWeightKg),
      'netWeightKg': serializer.toJson<int>(netWeightKg),
      'shortageKg': serializer.toJson<int>(shortageKg),
      'weighmentDate': serializer.toJson<String>(weighmentDate),
      'scaleName': serializer.toJson<String?>(scaleName),
      'slipNumber': serializer.toJson<String?>(slipNumber),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  Weighment copyWith({
    String? id,
    String? dealId,
    Value<int?> grossWeightKg = const Value.absent(),
    Value<int?> tareWeightKg = const Value.absent(),
    int? netWeightKg,
    int? shortageKg,
    String? weighmentDate,
    Value<String?> scaleName = const Value.absent(),
    Value<String?> slipNumber = const Value.absent(),
    DateTime? createdAt,
  }) => Weighment(
    id: id ?? this.id,
    dealId: dealId ?? this.dealId,
    grossWeightKg: grossWeightKg.present
        ? grossWeightKg.value
        : this.grossWeightKg,
    tareWeightKg: tareWeightKg.present ? tareWeightKg.value : this.tareWeightKg,
    netWeightKg: netWeightKg ?? this.netWeightKg,
    shortageKg: shortageKg ?? this.shortageKg,
    weighmentDate: weighmentDate ?? this.weighmentDate,
    scaleName: scaleName.present ? scaleName.value : this.scaleName,
    slipNumber: slipNumber.present ? slipNumber.value : this.slipNumber,
    createdAt: createdAt ?? this.createdAt,
  );
  Weighment copyWithCompanion(WeighmentsCompanion data) {
    return Weighment(
      id: data.id.present ? data.id.value : this.id,
      dealId: data.dealId.present ? data.dealId.value : this.dealId,
      grossWeightKg: data.grossWeightKg.present
          ? data.grossWeightKg.value
          : this.grossWeightKg,
      tareWeightKg: data.tareWeightKg.present
          ? data.tareWeightKg.value
          : this.tareWeightKg,
      netWeightKg: data.netWeightKg.present
          ? data.netWeightKg.value
          : this.netWeightKg,
      shortageKg: data.shortageKg.present
          ? data.shortageKg.value
          : this.shortageKg,
      weighmentDate: data.weighmentDate.present
          ? data.weighmentDate.value
          : this.weighmentDate,
      scaleName: data.scaleName.present ? data.scaleName.value : this.scaleName,
      slipNumber: data.slipNumber.present
          ? data.slipNumber.value
          : this.slipNumber,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Weighment(')
          ..write('id: $id, ')
          ..write('dealId: $dealId, ')
          ..write('grossWeightKg: $grossWeightKg, ')
          ..write('tareWeightKg: $tareWeightKg, ')
          ..write('netWeightKg: $netWeightKg, ')
          ..write('shortageKg: $shortageKg, ')
          ..write('weighmentDate: $weighmentDate, ')
          ..write('scaleName: $scaleName, ')
          ..write('slipNumber: $slipNumber, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    dealId,
    grossWeightKg,
    tareWeightKg,
    netWeightKg,
    shortageKg,
    weighmentDate,
    scaleName,
    slipNumber,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Weighment &&
          other.id == this.id &&
          other.dealId == this.dealId &&
          other.grossWeightKg == this.grossWeightKg &&
          other.tareWeightKg == this.tareWeightKg &&
          other.netWeightKg == this.netWeightKg &&
          other.shortageKg == this.shortageKg &&
          other.weighmentDate == this.weighmentDate &&
          other.scaleName == this.scaleName &&
          other.slipNumber == this.slipNumber &&
          other.createdAt == this.createdAt);
}

class WeighmentsCompanion extends UpdateCompanion<Weighment> {
  final Value<String> id;
  final Value<String> dealId;
  final Value<int?> grossWeightKg;
  final Value<int?> tareWeightKg;
  final Value<int> netWeightKg;
  final Value<int> shortageKg;
  final Value<String> weighmentDate;
  final Value<String?> scaleName;
  final Value<String?> slipNumber;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const WeighmentsCompanion({
    this.id = const Value.absent(),
    this.dealId = const Value.absent(),
    this.grossWeightKg = const Value.absent(),
    this.tareWeightKg = const Value.absent(),
    this.netWeightKg = const Value.absent(),
    this.shortageKg = const Value.absent(),
    this.weighmentDate = const Value.absent(),
    this.scaleName = const Value.absent(),
    this.slipNumber = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WeighmentsCompanion.insert({
    required String id,
    required String dealId,
    this.grossWeightKg = const Value.absent(),
    this.tareWeightKg = const Value.absent(),
    required int netWeightKg,
    this.shortageKg = const Value.absent(),
    required String weighmentDate,
    this.scaleName = const Value.absent(),
    this.slipNumber = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       dealId = Value(dealId),
       netWeightKg = Value(netWeightKg),
       weighmentDate = Value(weighmentDate),
       createdAt = Value(createdAt);
  static Insertable<Weighment> custom({
    Expression<String>? id,
    Expression<String>? dealId,
    Expression<int>? grossWeightKg,
    Expression<int>? tareWeightKg,
    Expression<int>? netWeightKg,
    Expression<int>? shortageKg,
    Expression<String>? weighmentDate,
    Expression<String>? scaleName,
    Expression<String>? slipNumber,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (dealId != null) 'deal_id': dealId,
      if (grossWeightKg != null) 'gross_weight_kg': grossWeightKg,
      if (tareWeightKg != null) 'tare_weight_kg': tareWeightKg,
      if (netWeightKg != null) 'net_weight_kg': netWeightKg,
      if (shortageKg != null) 'shortage_kg': shortageKg,
      if (weighmentDate != null) 'weighment_date': weighmentDate,
      if (scaleName != null) 'scale_name': scaleName,
      if (slipNumber != null) 'slip_number': slipNumber,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WeighmentsCompanion copyWith({
    Value<String>? id,
    Value<String>? dealId,
    Value<int?>? grossWeightKg,
    Value<int?>? tareWeightKg,
    Value<int>? netWeightKg,
    Value<int>? shortageKg,
    Value<String>? weighmentDate,
    Value<String?>? scaleName,
    Value<String?>? slipNumber,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return WeighmentsCompanion(
      id: id ?? this.id,
      dealId: dealId ?? this.dealId,
      grossWeightKg: grossWeightKg ?? this.grossWeightKg,
      tareWeightKg: tareWeightKg ?? this.tareWeightKg,
      netWeightKg: netWeightKg ?? this.netWeightKg,
      shortageKg: shortageKg ?? this.shortageKg,
      weighmentDate: weighmentDate ?? this.weighmentDate,
      scaleName: scaleName ?? this.scaleName,
      slipNumber: slipNumber ?? this.slipNumber,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (dealId.present) {
      map['deal_id'] = Variable<String>(dealId.value);
    }
    if (grossWeightKg.present) {
      map['gross_weight_kg'] = Variable<int>(grossWeightKg.value);
    }
    if (tareWeightKg.present) {
      map['tare_weight_kg'] = Variable<int>(tareWeightKg.value);
    }
    if (netWeightKg.present) {
      map['net_weight_kg'] = Variable<int>(netWeightKg.value);
    }
    if (shortageKg.present) {
      map['shortage_kg'] = Variable<int>(shortageKg.value);
    }
    if (weighmentDate.present) {
      map['weighment_date'] = Variable<String>(weighmentDate.value);
    }
    if (scaleName.present) {
      map['scale_name'] = Variable<String>(scaleName.value);
    }
    if (slipNumber.present) {
      map['slip_number'] = Variable<String>(slipNumber.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WeighmentsCompanion(')
          ..write('id: $id, ')
          ..write('dealId: $dealId, ')
          ..write('grossWeightKg: $grossWeightKg, ')
          ..write('tareWeightKg: $tareWeightKg, ')
          ..write('netWeightKg: $netWeightKg, ')
          ..write('shortageKg: $shortageKg, ')
          ..write('weighmentDate: $weighmentDate, ')
          ..write('scaleName: $scaleName, ')
          ..write('slipNumber: $slipNumber, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DeliveriesTable extends Deliveries
    with TableInfo<$DeliveriesTable, Delivery> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DeliveriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dealIdMeta = const VerificationMeta('dealId');
  @override
  late final GeneratedColumn<String> dealId = GeneratedColumn<String>(
    'deal_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES deals (id)',
    ),
  );
  static const VerificationMeta _deliveredWeightKgMeta = const VerificationMeta(
    'deliveredWeightKg',
  );
  @override
  late final GeneratedColumn<int> deliveredWeightKg = GeneratedColumn<int>(
    'delivered_weight_kg',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _shortageKgMeta = const VerificationMeta(
    'shortageKg',
  );
  @override
  late final GeneratedColumn<int> shortageKg = GeneratedColumn<int>(
    'shortage_kg',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _deliveryDateMeta = const VerificationMeta(
    'deliveryDate',
  );
  @override
  late final GeneratedColumn<String> deliveryDate = GeneratedColumn<String>(
    'delivery_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _receiverNameMeta = const VerificationMeta(
    'receiverName',
  );
  @override
  late final GeneratedColumn<String> receiverName = GeneratedColumn<String>(
    'receiver_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _destinationLocationMeta =
      const VerificationMeta('destinationLocation');
  @override
  late final GeneratedColumn<String> destinationLocation =
      GeneratedColumn<String>(
        'destination_location',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _receivingSlipNumberMeta =
      const VerificationMeta('receivingSlipNumber');
  @override
  late final GeneratedColumn<String> receivingSlipNumber =
      GeneratedColumn<String>(
        'receiving_slip_number',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _confirmedAtMeta = const VerificationMeta(
    'confirmedAt',
  );
  @override
  late final GeneratedColumn<DateTime> confirmedAt = GeneratedColumn<DateTime>(
    'confirmed_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    dealId,
    deliveredWeightKg,
    shortageKg,
    deliveryDate,
    status,
    receiverName,
    destinationLocation,
    receivingSlipNumber,
    notes,
    confirmedAt,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'deliveries';
  @override
  VerificationContext validateIntegrity(
    Insertable<Delivery> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('deal_id')) {
      context.handle(
        _dealIdMeta,
        dealId.isAcceptableOrUnknown(data['deal_id']!, _dealIdMeta),
      );
    } else if (isInserting) {
      context.missing(_dealIdMeta);
    }
    if (data.containsKey('delivered_weight_kg')) {
      context.handle(
        _deliveredWeightKgMeta,
        deliveredWeightKg.isAcceptableOrUnknown(
          data['delivered_weight_kg']!,
          _deliveredWeightKgMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_deliveredWeightKgMeta);
    }
    if (data.containsKey('shortage_kg')) {
      context.handle(
        _shortageKgMeta,
        shortageKg.isAcceptableOrUnknown(data['shortage_kg']!, _shortageKgMeta),
      );
    }
    if (data.containsKey('delivery_date')) {
      context.handle(
        _deliveryDateMeta,
        deliveryDate.isAcceptableOrUnknown(
          data['delivery_date']!,
          _deliveryDateMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_deliveryDateMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('receiver_name')) {
      context.handle(
        _receiverNameMeta,
        receiverName.isAcceptableOrUnknown(
          data['receiver_name']!,
          _receiverNameMeta,
        ),
      );
    }
    if (data.containsKey('destination_location')) {
      context.handle(
        _destinationLocationMeta,
        destinationLocation.isAcceptableOrUnknown(
          data['destination_location']!,
          _destinationLocationMeta,
        ),
      );
    }
    if (data.containsKey('receiving_slip_number')) {
      context.handle(
        _receivingSlipNumberMeta,
        receivingSlipNumber.isAcceptableOrUnknown(
          data['receiving_slip_number']!,
          _receivingSlipNumberMeta,
        ),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('confirmed_at')) {
      context.handle(
        _confirmedAtMeta,
        confirmedAt.isAcceptableOrUnknown(
          data['confirmed_at']!,
          _confirmedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_confirmedAtMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Delivery map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Delivery(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      dealId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}deal_id'],
      )!,
      deliveredWeightKg: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}delivered_weight_kg'],
      )!,
      shortageKg: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}shortage_kg'],
      )!,
      deliveryDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}delivery_date'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      receiverName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}receiver_name'],
      ),
      destinationLocation: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}destination_location'],
      ),
      receivingSlipNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}receiving_slip_number'],
      ),
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      ),
      confirmedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}confirmed_at'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $DeliveriesTable createAlias(String alias) {
    return $DeliveriesTable(attachedDatabase, alias);
  }
}

class Delivery extends DataClass implements Insertable<Delivery> {
  final String id;
  final String dealId;
  final int deliveredWeightKg;
  final int shortageKg;
  final String deliveryDate;
  final String status;
  final String? receiverName;
  final String? destinationLocation;
  final String? receivingSlipNumber;
  final String? notes;
  final DateTime confirmedAt;
  final DateTime createdAt;
  const Delivery({
    required this.id,
    required this.dealId,
    required this.deliveredWeightKg,
    required this.shortageKg,
    required this.deliveryDate,
    required this.status,
    this.receiverName,
    this.destinationLocation,
    this.receivingSlipNumber,
    this.notes,
    required this.confirmedAt,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['deal_id'] = Variable<String>(dealId);
    map['delivered_weight_kg'] = Variable<int>(deliveredWeightKg);
    map['shortage_kg'] = Variable<int>(shortageKg);
    map['delivery_date'] = Variable<String>(deliveryDate);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || receiverName != null) {
      map['receiver_name'] = Variable<String>(receiverName);
    }
    if (!nullToAbsent || destinationLocation != null) {
      map['destination_location'] = Variable<String>(destinationLocation);
    }
    if (!nullToAbsent || receivingSlipNumber != null) {
      map['receiving_slip_number'] = Variable<String>(receivingSlipNumber);
    }
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    map['confirmed_at'] = Variable<DateTime>(confirmedAt);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  DeliveriesCompanion toCompanion(bool nullToAbsent) {
    return DeliveriesCompanion(
      id: Value(id),
      dealId: Value(dealId),
      deliveredWeightKg: Value(deliveredWeightKg),
      shortageKg: Value(shortageKg),
      deliveryDate: Value(deliveryDate),
      status: Value(status),
      receiverName: receiverName == null && nullToAbsent
          ? const Value.absent()
          : Value(receiverName),
      destinationLocation: destinationLocation == null && nullToAbsent
          ? const Value.absent()
          : Value(destinationLocation),
      receivingSlipNumber: receivingSlipNumber == null && nullToAbsent
          ? const Value.absent()
          : Value(receivingSlipNumber),
      notes: notes == null && nullToAbsent
          ? const Value.absent()
          : Value(notes),
      confirmedAt: Value(confirmedAt),
      createdAt: Value(createdAt),
    );
  }

  factory Delivery.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Delivery(
      id: serializer.fromJson<String>(json['id']),
      dealId: serializer.fromJson<String>(json['dealId']),
      deliveredWeightKg: serializer.fromJson<int>(json['deliveredWeightKg']),
      shortageKg: serializer.fromJson<int>(json['shortageKg']),
      deliveryDate: serializer.fromJson<String>(json['deliveryDate']),
      status: serializer.fromJson<String>(json['status']),
      receiverName: serializer.fromJson<String?>(json['receiverName']),
      destinationLocation: serializer.fromJson<String?>(
        json['destinationLocation'],
      ),
      receivingSlipNumber: serializer.fromJson<String?>(
        json['receivingSlipNumber'],
      ),
      notes: serializer.fromJson<String?>(json['notes']),
      confirmedAt: serializer.fromJson<DateTime>(json['confirmedAt']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'dealId': serializer.toJson<String>(dealId),
      'deliveredWeightKg': serializer.toJson<int>(deliveredWeightKg),
      'shortageKg': serializer.toJson<int>(shortageKg),
      'deliveryDate': serializer.toJson<String>(deliveryDate),
      'status': serializer.toJson<String>(status),
      'receiverName': serializer.toJson<String?>(receiverName),
      'destinationLocation': serializer.toJson<String?>(destinationLocation),
      'receivingSlipNumber': serializer.toJson<String?>(receivingSlipNumber),
      'notes': serializer.toJson<String?>(notes),
      'confirmedAt': serializer.toJson<DateTime>(confirmedAt),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  Delivery copyWith({
    String? id,
    String? dealId,
    int? deliveredWeightKg,
    int? shortageKg,
    String? deliveryDate,
    String? status,
    Value<String?> receiverName = const Value.absent(),
    Value<String?> destinationLocation = const Value.absent(),
    Value<String?> receivingSlipNumber = const Value.absent(),
    Value<String?> notes = const Value.absent(),
    DateTime? confirmedAt,
    DateTime? createdAt,
  }) => Delivery(
    id: id ?? this.id,
    dealId: dealId ?? this.dealId,
    deliveredWeightKg: deliveredWeightKg ?? this.deliveredWeightKg,
    shortageKg: shortageKg ?? this.shortageKg,
    deliveryDate: deliveryDate ?? this.deliveryDate,
    status: status ?? this.status,
    receiverName: receiverName.present ? receiverName.value : this.receiverName,
    destinationLocation: destinationLocation.present
        ? destinationLocation.value
        : this.destinationLocation,
    receivingSlipNumber: receivingSlipNumber.present
        ? receivingSlipNumber.value
        : this.receivingSlipNumber,
    notes: notes.present ? notes.value : this.notes,
    confirmedAt: confirmedAt ?? this.confirmedAt,
    createdAt: createdAt ?? this.createdAt,
  );
  Delivery copyWithCompanion(DeliveriesCompanion data) {
    return Delivery(
      id: data.id.present ? data.id.value : this.id,
      dealId: data.dealId.present ? data.dealId.value : this.dealId,
      deliveredWeightKg: data.deliveredWeightKg.present
          ? data.deliveredWeightKg.value
          : this.deliveredWeightKg,
      shortageKg: data.shortageKg.present
          ? data.shortageKg.value
          : this.shortageKg,
      deliveryDate: data.deliveryDate.present
          ? data.deliveryDate.value
          : this.deliveryDate,
      status: data.status.present ? data.status.value : this.status,
      receiverName: data.receiverName.present
          ? data.receiverName.value
          : this.receiverName,
      destinationLocation: data.destinationLocation.present
          ? data.destinationLocation.value
          : this.destinationLocation,
      receivingSlipNumber: data.receivingSlipNumber.present
          ? data.receivingSlipNumber.value
          : this.receivingSlipNumber,
      notes: data.notes.present ? data.notes.value : this.notes,
      confirmedAt: data.confirmedAt.present
          ? data.confirmedAt.value
          : this.confirmedAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Delivery(')
          ..write('id: $id, ')
          ..write('dealId: $dealId, ')
          ..write('deliveredWeightKg: $deliveredWeightKg, ')
          ..write('shortageKg: $shortageKg, ')
          ..write('deliveryDate: $deliveryDate, ')
          ..write('status: $status, ')
          ..write('receiverName: $receiverName, ')
          ..write('destinationLocation: $destinationLocation, ')
          ..write('receivingSlipNumber: $receivingSlipNumber, ')
          ..write('notes: $notes, ')
          ..write('confirmedAt: $confirmedAt, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    dealId,
    deliveredWeightKg,
    shortageKg,
    deliveryDate,
    status,
    receiverName,
    destinationLocation,
    receivingSlipNumber,
    notes,
    confirmedAt,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Delivery &&
          other.id == this.id &&
          other.dealId == this.dealId &&
          other.deliveredWeightKg == this.deliveredWeightKg &&
          other.shortageKg == this.shortageKg &&
          other.deliveryDate == this.deliveryDate &&
          other.status == this.status &&
          other.receiverName == this.receiverName &&
          other.destinationLocation == this.destinationLocation &&
          other.receivingSlipNumber == this.receivingSlipNumber &&
          other.notes == this.notes &&
          other.confirmedAt == this.confirmedAt &&
          other.createdAt == this.createdAt);
}

class DeliveriesCompanion extends UpdateCompanion<Delivery> {
  final Value<String> id;
  final Value<String> dealId;
  final Value<int> deliveredWeightKg;
  final Value<int> shortageKg;
  final Value<String> deliveryDate;
  final Value<String> status;
  final Value<String?> receiverName;
  final Value<String?> destinationLocation;
  final Value<String?> receivingSlipNumber;
  final Value<String?> notes;
  final Value<DateTime> confirmedAt;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const DeliveriesCompanion({
    this.id = const Value.absent(),
    this.dealId = const Value.absent(),
    this.deliveredWeightKg = const Value.absent(),
    this.shortageKg = const Value.absent(),
    this.deliveryDate = const Value.absent(),
    this.status = const Value.absent(),
    this.receiverName = const Value.absent(),
    this.destinationLocation = const Value.absent(),
    this.receivingSlipNumber = const Value.absent(),
    this.notes = const Value.absent(),
    this.confirmedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DeliveriesCompanion.insert({
    required String id,
    required String dealId,
    required int deliveredWeightKg,
    this.shortageKg = const Value.absent(),
    required String deliveryDate,
    required String status,
    this.receiverName = const Value.absent(),
    this.destinationLocation = const Value.absent(),
    this.receivingSlipNumber = const Value.absent(),
    this.notes = const Value.absent(),
    required DateTime confirmedAt,
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       dealId = Value(dealId),
       deliveredWeightKg = Value(deliveredWeightKg),
       deliveryDate = Value(deliveryDate),
       status = Value(status),
       confirmedAt = Value(confirmedAt),
       createdAt = Value(createdAt);
  static Insertable<Delivery> custom({
    Expression<String>? id,
    Expression<String>? dealId,
    Expression<int>? deliveredWeightKg,
    Expression<int>? shortageKg,
    Expression<String>? deliveryDate,
    Expression<String>? status,
    Expression<String>? receiverName,
    Expression<String>? destinationLocation,
    Expression<String>? receivingSlipNumber,
    Expression<String>? notes,
    Expression<DateTime>? confirmedAt,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (dealId != null) 'deal_id': dealId,
      if (deliveredWeightKg != null) 'delivered_weight_kg': deliveredWeightKg,
      if (shortageKg != null) 'shortage_kg': shortageKg,
      if (deliveryDate != null) 'delivery_date': deliveryDate,
      if (status != null) 'status': status,
      if (receiverName != null) 'receiver_name': receiverName,
      if (destinationLocation != null)
        'destination_location': destinationLocation,
      if (receivingSlipNumber != null)
        'receiving_slip_number': receivingSlipNumber,
      if (notes != null) 'notes': notes,
      if (confirmedAt != null) 'confirmed_at': confirmedAt,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DeliveriesCompanion copyWith({
    Value<String>? id,
    Value<String>? dealId,
    Value<int>? deliveredWeightKg,
    Value<int>? shortageKg,
    Value<String>? deliveryDate,
    Value<String>? status,
    Value<String?>? receiverName,
    Value<String?>? destinationLocation,
    Value<String?>? receivingSlipNumber,
    Value<String?>? notes,
    Value<DateTime>? confirmedAt,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return DeliveriesCompanion(
      id: id ?? this.id,
      dealId: dealId ?? this.dealId,
      deliveredWeightKg: deliveredWeightKg ?? this.deliveredWeightKg,
      shortageKg: shortageKg ?? this.shortageKg,
      deliveryDate: deliveryDate ?? this.deliveryDate,
      status: status ?? this.status,
      receiverName: receiverName ?? this.receiverName,
      destinationLocation: destinationLocation ?? this.destinationLocation,
      receivingSlipNumber: receivingSlipNumber ?? this.receivingSlipNumber,
      notes: notes ?? this.notes,
      confirmedAt: confirmedAt ?? this.confirmedAt,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (dealId.present) {
      map['deal_id'] = Variable<String>(dealId.value);
    }
    if (deliveredWeightKg.present) {
      map['delivered_weight_kg'] = Variable<int>(deliveredWeightKg.value);
    }
    if (shortageKg.present) {
      map['shortage_kg'] = Variable<int>(shortageKg.value);
    }
    if (deliveryDate.present) {
      map['delivery_date'] = Variable<String>(deliveryDate.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (receiverName.present) {
      map['receiver_name'] = Variable<String>(receiverName.value);
    }
    if (destinationLocation.present) {
      map['destination_location'] = Variable<String>(destinationLocation.value);
    }
    if (receivingSlipNumber.present) {
      map['receiving_slip_number'] = Variable<String>(
        receivingSlipNumber.value,
      );
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (confirmedAt.present) {
      map['confirmed_at'] = Variable<DateTime>(confirmedAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DeliveriesCompanion(')
          ..write('id: $id, ')
          ..write('dealId: $dealId, ')
          ..write('deliveredWeightKg: $deliveredWeightKg, ')
          ..write('shortageKg: $shortageKg, ')
          ..write('deliveryDate: $deliveryDate, ')
          ..write('status: $status, ')
          ..write('receiverName: $receiverName, ')
          ..write('destinationLocation: $destinationLocation, ')
          ..write('receivingSlipNumber: $receivingSlipNumber, ')
          ..write('notes: $notes, ')
          ..write('confirmedAt: $confirmedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $VirtualInventoryLotsTable extends VirtualInventoryLots
    with TableInfo<$VirtualInventoryLotsTable, VirtualInventoryLot> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $VirtualInventoryLotsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dealIdMeta = const VerificationMeta('dealId');
  @override
  late final GeneratedColumn<String> dealId = GeneratedColumn<String>(
    'deal_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES deals (id)',
    ),
  );
  static const VerificationMeta _weightKgMeta = const VerificationMeta(
    'weightKg',
  );
  @override
  late final GeneratedColumn<int> weightKg = GeneratedColumn<int>(
    'weight_kg',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _costBasisPaisaMeta = const VerificationMeta(
    'costBasisPaisa',
  );
  @override
  late final GeneratedColumn<int> costBasisPaisa = GeneratedColumn<int>(
    'cost_basis_paisa',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isReleasedMeta = const VerificationMeta(
    'isReleased',
  );
  @override
  late final GeneratedColumn<bool> isReleased = GeneratedColumn<bool>(
    'is_released',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_released" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _releasedAtMeta = const VerificationMeta(
    'releasedAt',
  );
  @override
  late final GeneratedColumn<DateTime> releasedAt = GeneratedColumn<DateTime>(
    'released_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _cogsAmountPaisaMeta = const VerificationMeta(
    'cogsAmountPaisa',
  );
  @override
  late final GeneratedColumn<int> cogsAmountPaisa = GeneratedColumn<int>(
    'cogs_amount_paisa',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    dealId,
    weightKg,
    costBasisPaisa,
    isReleased,
    releasedAt,
    cogsAmountPaisa,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'virtual_inventory_lots';
  @override
  VerificationContext validateIntegrity(
    Insertable<VirtualInventoryLot> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('deal_id')) {
      context.handle(
        _dealIdMeta,
        dealId.isAcceptableOrUnknown(data['deal_id']!, _dealIdMeta),
      );
    } else if (isInserting) {
      context.missing(_dealIdMeta);
    }
    if (data.containsKey('weight_kg')) {
      context.handle(
        _weightKgMeta,
        weightKg.isAcceptableOrUnknown(data['weight_kg']!, _weightKgMeta),
      );
    } else if (isInserting) {
      context.missing(_weightKgMeta);
    }
    if (data.containsKey('cost_basis_paisa')) {
      context.handle(
        _costBasisPaisaMeta,
        costBasisPaisa.isAcceptableOrUnknown(
          data['cost_basis_paisa']!,
          _costBasisPaisaMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_costBasisPaisaMeta);
    }
    if (data.containsKey('is_released')) {
      context.handle(
        _isReleasedMeta,
        isReleased.isAcceptableOrUnknown(data['is_released']!, _isReleasedMeta),
      );
    }
    if (data.containsKey('released_at')) {
      context.handle(
        _releasedAtMeta,
        releasedAt.isAcceptableOrUnknown(data['released_at']!, _releasedAtMeta),
      );
    }
    if (data.containsKey('cogs_amount_paisa')) {
      context.handle(
        _cogsAmountPaisaMeta,
        cogsAmountPaisa.isAcceptableOrUnknown(
          data['cogs_amount_paisa']!,
          _cogsAmountPaisaMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  VirtualInventoryLot map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return VirtualInventoryLot(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      dealId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}deal_id'],
      )!,
      weightKg: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}weight_kg'],
      )!,
      costBasisPaisa: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}cost_basis_paisa'],
      )!,
      isReleased: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_released'],
      )!,
      releasedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}released_at'],
      ),
      cogsAmountPaisa: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}cogs_amount_paisa'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $VirtualInventoryLotsTable createAlias(String alias) {
    return $VirtualInventoryLotsTable(attachedDatabase, alias);
  }
}

class VirtualInventoryLot extends DataClass
    implements Insertable<VirtualInventoryLot> {
  final String id;
  final String dealId;
  final int weightKg;
  final int costBasisPaisa;
  final bool isReleased;
  final DateTime? releasedAt;
  final int? cogsAmountPaisa;
  final DateTime createdAt;
  const VirtualInventoryLot({
    required this.id,
    required this.dealId,
    required this.weightKg,
    required this.costBasisPaisa,
    required this.isReleased,
    this.releasedAt,
    this.cogsAmountPaisa,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['deal_id'] = Variable<String>(dealId);
    map['weight_kg'] = Variable<int>(weightKg);
    map['cost_basis_paisa'] = Variable<int>(costBasisPaisa);
    map['is_released'] = Variable<bool>(isReleased);
    if (!nullToAbsent || releasedAt != null) {
      map['released_at'] = Variable<DateTime>(releasedAt);
    }
    if (!nullToAbsent || cogsAmountPaisa != null) {
      map['cogs_amount_paisa'] = Variable<int>(cogsAmountPaisa);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  VirtualInventoryLotsCompanion toCompanion(bool nullToAbsent) {
    return VirtualInventoryLotsCompanion(
      id: Value(id),
      dealId: Value(dealId),
      weightKg: Value(weightKg),
      costBasisPaisa: Value(costBasisPaisa),
      isReleased: Value(isReleased),
      releasedAt: releasedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(releasedAt),
      cogsAmountPaisa: cogsAmountPaisa == null && nullToAbsent
          ? const Value.absent()
          : Value(cogsAmountPaisa),
      createdAt: Value(createdAt),
    );
  }

  factory VirtualInventoryLot.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return VirtualInventoryLot(
      id: serializer.fromJson<String>(json['id']),
      dealId: serializer.fromJson<String>(json['dealId']),
      weightKg: serializer.fromJson<int>(json['weightKg']),
      costBasisPaisa: serializer.fromJson<int>(json['costBasisPaisa']),
      isReleased: serializer.fromJson<bool>(json['isReleased']),
      releasedAt: serializer.fromJson<DateTime?>(json['releasedAt']),
      cogsAmountPaisa: serializer.fromJson<int?>(json['cogsAmountPaisa']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'dealId': serializer.toJson<String>(dealId),
      'weightKg': serializer.toJson<int>(weightKg),
      'costBasisPaisa': serializer.toJson<int>(costBasisPaisa),
      'isReleased': serializer.toJson<bool>(isReleased),
      'releasedAt': serializer.toJson<DateTime?>(releasedAt),
      'cogsAmountPaisa': serializer.toJson<int?>(cogsAmountPaisa),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  VirtualInventoryLot copyWith({
    String? id,
    String? dealId,
    int? weightKg,
    int? costBasisPaisa,
    bool? isReleased,
    Value<DateTime?> releasedAt = const Value.absent(),
    Value<int?> cogsAmountPaisa = const Value.absent(),
    DateTime? createdAt,
  }) => VirtualInventoryLot(
    id: id ?? this.id,
    dealId: dealId ?? this.dealId,
    weightKg: weightKg ?? this.weightKg,
    costBasisPaisa: costBasisPaisa ?? this.costBasisPaisa,
    isReleased: isReleased ?? this.isReleased,
    releasedAt: releasedAt.present ? releasedAt.value : this.releasedAt,
    cogsAmountPaisa: cogsAmountPaisa.present
        ? cogsAmountPaisa.value
        : this.cogsAmountPaisa,
    createdAt: createdAt ?? this.createdAt,
  );
  VirtualInventoryLot copyWithCompanion(VirtualInventoryLotsCompanion data) {
    return VirtualInventoryLot(
      id: data.id.present ? data.id.value : this.id,
      dealId: data.dealId.present ? data.dealId.value : this.dealId,
      weightKg: data.weightKg.present ? data.weightKg.value : this.weightKg,
      costBasisPaisa: data.costBasisPaisa.present
          ? data.costBasisPaisa.value
          : this.costBasisPaisa,
      isReleased: data.isReleased.present
          ? data.isReleased.value
          : this.isReleased,
      releasedAt: data.releasedAt.present
          ? data.releasedAt.value
          : this.releasedAt,
      cogsAmountPaisa: data.cogsAmountPaisa.present
          ? data.cogsAmountPaisa.value
          : this.cogsAmountPaisa,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('VirtualInventoryLot(')
          ..write('id: $id, ')
          ..write('dealId: $dealId, ')
          ..write('weightKg: $weightKg, ')
          ..write('costBasisPaisa: $costBasisPaisa, ')
          ..write('isReleased: $isReleased, ')
          ..write('releasedAt: $releasedAt, ')
          ..write('cogsAmountPaisa: $cogsAmountPaisa, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    dealId,
    weightKg,
    costBasisPaisa,
    isReleased,
    releasedAt,
    cogsAmountPaisa,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is VirtualInventoryLot &&
          other.id == this.id &&
          other.dealId == this.dealId &&
          other.weightKg == this.weightKg &&
          other.costBasisPaisa == this.costBasisPaisa &&
          other.isReleased == this.isReleased &&
          other.releasedAt == this.releasedAt &&
          other.cogsAmountPaisa == this.cogsAmountPaisa &&
          other.createdAt == this.createdAt);
}

class VirtualInventoryLotsCompanion
    extends UpdateCompanion<VirtualInventoryLot> {
  final Value<String> id;
  final Value<String> dealId;
  final Value<int> weightKg;
  final Value<int> costBasisPaisa;
  final Value<bool> isReleased;
  final Value<DateTime?> releasedAt;
  final Value<int?> cogsAmountPaisa;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const VirtualInventoryLotsCompanion({
    this.id = const Value.absent(),
    this.dealId = const Value.absent(),
    this.weightKg = const Value.absent(),
    this.costBasisPaisa = const Value.absent(),
    this.isReleased = const Value.absent(),
    this.releasedAt = const Value.absent(),
    this.cogsAmountPaisa = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  VirtualInventoryLotsCompanion.insert({
    required String id,
    required String dealId,
    required int weightKg,
    required int costBasisPaisa,
    this.isReleased = const Value.absent(),
    this.releasedAt = const Value.absent(),
    this.cogsAmountPaisa = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       dealId = Value(dealId),
       weightKg = Value(weightKg),
       costBasisPaisa = Value(costBasisPaisa),
       createdAt = Value(createdAt);
  static Insertable<VirtualInventoryLot> custom({
    Expression<String>? id,
    Expression<String>? dealId,
    Expression<int>? weightKg,
    Expression<int>? costBasisPaisa,
    Expression<bool>? isReleased,
    Expression<DateTime>? releasedAt,
    Expression<int>? cogsAmountPaisa,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (dealId != null) 'deal_id': dealId,
      if (weightKg != null) 'weight_kg': weightKg,
      if (costBasisPaisa != null) 'cost_basis_paisa': costBasisPaisa,
      if (isReleased != null) 'is_released': isReleased,
      if (releasedAt != null) 'released_at': releasedAt,
      if (cogsAmountPaisa != null) 'cogs_amount_paisa': cogsAmountPaisa,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  VirtualInventoryLotsCompanion copyWith({
    Value<String>? id,
    Value<String>? dealId,
    Value<int>? weightKg,
    Value<int>? costBasisPaisa,
    Value<bool>? isReleased,
    Value<DateTime?>? releasedAt,
    Value<int?>? cogsAmountPaisa,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return VirtualInventoryLotsCompanion(
      id: id ?? this.id,
      dealId: dealId ?? this.dealId,
      weightKg: weightKg ?? this.weightKg,
      costBasisPaisa: costBasisPaisa ?? this.costBasisPaisa,
      isReleased: isReleased ?? this.isReleased,
      releasedAt: releasedAt ?? this.releasedAt,
      cogsAmountPaisa: cogsAmountPaisa ?? this.cogsAmountPaisa,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (dealId.present) {
      map['deal_id'] = Variable<String>(dealId.value);
    }
    if (weightKg.present) {
      map['weight_kg'] = Variable<int>(weightKg.value);
    }
    if (costBasisPaisa.present) {
      map['cost_basis_paisa'] = Variable<int>(costBasisPaisa.value);
    }
    if (isReleased.present) {
      map['is_released'] = Variable<bool>(isReleased.value);
    }
    if (releasedAt.present) {
      map['released_at'] = Variable<DateTime>(releasedAt.value);
    }
    if (cogsAmountPaisa.present) {
      map['cogs_amount_paisa'] = Variable<int>(cogsAmountPaisa.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('VirtualInventoryLotsCompanion(')
          ..write('id: $id, ')
          ..write('dealId: $dealId, ')
          ..write('weightKg: $weightKg, ')
          ..write('costBasisPaisa: $costBasisPaisa, ')
          ..write('isReleased: $isReleased, ')
          ..write('releasedAt: $releasedAt, ')
          ..write('cogsAmountPaisa: $cogsAmountPaisa, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PaymentVouchersTable extends PaymentVouchers
    with TableInfo<$PaymentVouchersTable, PaymentVoucher> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PaymentVouchersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _operationIdMeta = const VerificationMeta(
    'operationId',
  );
  @override
  late final GeneratedColumn<String> operationId = GeneratedColumn<String>(
    'operation_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _dealerIdMeta = const VerificationMeta(
    'dealerId',
  );
  @override
  late final GeneratedColumn<String> dealerId = GeneratedColumn<String>(
    'dealer_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _voucherTypeMeta = const VerificationMeta(
    'voucherType',
  );
  @override
  late final GeneratedColumn<String> voucherType = GeneratedColumn<String>(
    'voucher_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _accountIdMeta = const VerificationMeta(
    'accountId',
  );
  @override
  late final GeneratedColumn<String> accountId = GeneratedColumn<String>(
    'account_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES bank_accounts (id)',
    ),
  );
  static const VerificationMeta _destinationAccountIdMeta =
      const VerificationMeta('destinationAccountId');
  @override
  late final GeneratedColumn<String> destinationAccountId =
      GeneratedColumn<String>(
        'destination_account_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES bank_accounts (id)',
        ),
      );
  static const VerificationMeta _partyIdMeta = const VerificationMeta(
    'partyId',
  );
  @override
  late final GeneratedColumn<String> partyId = GeneratedColumn<String>(
    'party_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES parties (id)',
    ),
  );
  static const VerificationMeta _dealIdMeta = const VerificationMeta('dealId');
  @override
  late final GeneratedColumn<String> dealId = GeneratedColumn<String>(
    'deal_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES deals (id)',
    ),
  );
  static const VerificationMeta _amountPaisaMeta = const VerificationMeta(
    'amountPaisa',
  );
  @override
  late final GeneratedColumn<int> amountPaisa = GeneratedColumn<int>(
    'amount_paisa',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _paymentDateMeta = const VerificationMeta(
    'paymentDate',
  );
  @override
  late final GeneratedColumn<String> paymentDate = GeneratedColumn<String>(
    'payment_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isReversedMeta = const VerificationMeta(
    'isReversed',
  );
  @override
  late final GeneratedColumn<bool> isReversed = GeneratedColumn<bool>(
    'is_reversed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_reversed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _reversalOfIdMeta = const VerificationMeta(
    'reversalOfId',
  );
  @override
  late final GeneratedColumn<String> reversalOfId = GeneratedColumn<String>(
    'reversal_of_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    operationId,
    dealerId,
    voucherType,
    accountId,
    destinationAccountId,
    partyId,
    dealId,
    amountPaisa,
    paymentDate,
    notes,
    isReversed,
    reversalOfId,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'payment_vouchers';
  @override
  VerificationContext validateIntegrity(
    Insertable<PaymentVoucher> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('operation_id')) {
      context.handle(
        _operationIdMeta,
        operationId.isAcceptableOrUnknown(
          data['operation_id']!,
          _operationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_operationIdMeta);
    }
    if (data.containsKey('dealer_id')) {
      context.handle(
        _dealerIdMeta,
        dealerId.isAcceptableOrUnknown(data['dealer_id']!, _dealerIdMeta),
      );
    } else if (isInserting) {
      context.missing(_dealerIdMeta);
    }
    if (data.containsKey('voucher_type')) {
      context.handle(
        _voucherTypeMeta,
        voucherType.isAcceptableOrUnknown(
          data['voucher_type']!,
          _voucherTypeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_voucherTypeMeta);
    }
    if (data.containsKey('account_id')) {
      context.handle(
        _accountIdMeta,
        accountId.isAcceptableOrUnknown(data['account_id']!, _accountIdMeta),
      );
    } else if (isInserting) {
      context.missing(_accountIdMeta);
    }
    if (data.containsKey('destination_account_id')) {
      context.handle(
        _destinationAccountIdMeta,
        destinationAccountId.isAcceptableOrUnknown(
          data['destination_account_id']!,
          _destinationAccountIdMeta,
        ),
      );
    }
    if (data.containsKey('party_id')) {
      context.handle(
        _partyIdMeta,
        partyId.isAcceptableOrUnknown(data['party_id']!, _partyIdMeta),
      );
    }
    if (data.containsKey('deal_id')) {
      context.handle(
        _dealIdMeta,
        dealId.isAcceptableOrUnknown(data['deal_id']!, _dealIdMeta),
      );
    }
    if (data.containsKey('amount_paisa')) {
      context.handle(
        _amountPaisaMeta,
        amountPaisa.isAcceptableOrUnknown(
          data['amount_paisa']!,
          _amountPaisaMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_amountPaisaMeta);
    }
    if (data.containsKey('payment_date')) {
      context.handle(
        _paymentDateMeta,
        paymentDate.isAcceptableOrUnknown(
          data['payment_date']!,
          _paymentDateMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_paymentDateMeta);
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('is_reversed')) {
      context.handle(
        _isReversedMeta,
        isReversed.isAcceptableOrUnknown(data['is_reversed']!, _isReversedMeta),
      );
    }
    if (data.containsKey('reversal_of_id')) {
      context.handle(
        _reversalOfIdMeta,
        reversalOfId.isAcceptableOrUnknown(
          data['reversal_of_id']!,
          _reversalOfIdMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PaymentVoucher map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PaymentVoucher(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      operationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}operation_id'],
      )!,
      dealerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dealer_id'],
      )!,
      voucherType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}voucher_type'],
      )!,
      accountId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}account_id'],
      )!,
      destinationAccountId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}destination_account_id'],
      ),
      partyId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}party_id'],
      ),
      dealId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}deal_id'],
      ),
      amountPaisa: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}amount_paisa'],
      )!,
      paymentDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payment_date'],
      )!,
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      ),
      isReversed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_reversed'],
      )!,
      reversalOfId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reversal_of_id'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $PaymentVouchersTable createAlias(String alias) {
    return $PaymentVouchersTable(attachedDatabase, alias);
  }
}

class PaymentVoucher extends DataClass implements Insertable<PaymentVoucher> {
  final String id;
  final String operationId;
  final String dealerId;
  final String voucherType;
  final String accountId;
  final String? destinationAccountId;
  final String? partyId;
  final String? dealId;
  final int amountPaisa;
  final String paymentDate;
  final String? notes;
  final bool isReversed;
  final String? reversalOfId;
  final DateTime createdAt;
  const PaymentVoucher({
    required this.id,
    required this.operationId,
    required this.dealerId,
    required this.voucherType,
    required this.accountId,
    this.destinationAccountId,
    this.partyId,
    this.dealId,
    required this.amountPaisa,
    required this.paymentDate,
    this.notes,
    required this.isReversed,
    this.reversalOfId,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['operation_id'] = Variable<String>(operationId);
    map['dealer_id'] = Variable<String>(dealerId);
    map['voucher_type'] = Variable<String>(voucherType);
    map['account_id'] = Variable<String>(accountId);
    if (!nullToAbsent || destinationAccountId != null) {
      map['destination_account_id'] = Variable<String>(destinationAccountId);
    }
    if (!nullToAbsent || partyId != null) {
      map['party_id'] = Variable<String>(partyId);
    }
    if (!nullToAbsent || dealId != null) {
      map['deal_id'] = Variable<String>(dealId);
    }
    map['amount_paisa'] = Variable<int>(amountPaisa);
    map['payment_date'] = Variable<String>(paymentDate);
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    map['is_reversed'] = Variable<bool>(isReversed);
    if (!nullToAbsent || reversalOfId != null) {
      map['reversal_of_id'] = Variable<String>(reversalOfId);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  PaymentVouchersCompanion toCompanion(bool nullToAbsent) {
    return PaymentVouchersCompanion(
      id: Value(id),
      operationId: Value(operationId),
      dealerId: Value(dealerId),
      voucherType: Value(voucherType),
      accountId: Value(accountId),
      destinationAccountId: destinationAccountId == null && nullToAbsent
          ? const Value.absent()
          : Value(destinationAccountId),
      partyId: partyId == null && nullToAbsent
          ? const Value.absent()
          : Value(partyId),
      dealId: dealId == null && nullToAbsent
          ? const Value.absent()
          : Value(dealId),
      amountPaisa: Value(amountPaisa),
      paymentDate: Value(paymentDate),
      notes: notes == null && nullToAbsent
          ? const Value.absent()
          : Value(notes),
      isReversed: Value(isReversed),
      reversalOfId: reversalOfId == null && nullToAbsent
          ? const Value.absent()
          : Value(reversalOfId),
      createdAt: Value(createdAt),
    );
  }

  factory PaymentVoucher.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PaymentVoucher(
      id: serializer.fromJson<String>(json['id']),
      operationId: serializer.fromJson<String>(json['operationId']),
      dealerId: serializer.fromJson<String>(json['dealerId']),
      voucherType: serializer.fromJson<String>(json['voucherType']),
      accountId: serializer.fromJson<String>(json['accountId']),
      destinationAccountId: serializer.fromJson<String?>(
        json['destinationAccountId'],
      ),
      partyId: serializer.fromJson<String?>(json['partyId']),
      dealId: serializer.fromJson<String?>(json['dealId']),
      amountPaisa: serializer.fromJson<int>(json['amountPaisa']),
      paymentDate: serializer.fromJson<String>(json['paymentDate']),
      notes: serializer.fromJson<String?>(json['notes']),
      isReversed: serializer.fromJson<bool>(json['isReversed']),
      reversalOfId: serializer.fromJson<String?>(json['reversalOfId']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'operationId': serializer.toJson<String>(operationId),
      'dealerId': serializer.toJson<String>(dealerId),
      'voucherType': serializer.toJson<String>(voucherType),
      'accountId': serializer.toJson<String>(accountId),
      'destinationAccountId': serializer.toJson<String?>(destinationAccountId),
      'partyId': serializer.toJson<String?>(partyId),
      'dealId': serializer.toJson<String?>(dealId),
      'amountPaisa': serializer.toJson<int>(amountPaisa),
      'paymentDate': serializer.toJson<String>(paymentDate),
      'notes': serializer.toJson<String?>(notes),
      'isReversed': serializer.toJson<bool>(isReversed),
      'reversalOfId': serializer.toJson<String?>(reversalOfId),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  PaymentVoucher copyWith({
    String? id,
    String? operationId,
    String? dealerId,
    String? voucherType,
    String? accountId,
    Value<String?> destinationAccountId = const Value.absent(),
    Value<String?> partyId = const Value.absent(),
    Value<String?> dealId = const Value.absent(),
    int? amountPaisa,
    String? paymentDate,
    Value<String?> notes = const Value.absent(),
    bool? isReversed,
    Value<String?> reversalOfId = const Value.absent(),
    DateTime? createdAt,
  }) => PaymentVoucher(
    id: id ?? this.id,
    operationId: operationId ?? this.operationId,
    dealerId: dealerId ?? this.dealerId,
    voucherType: voucherType ?? this.voucherType,
    accountId: accountId ?? this.accountId,
    destinationAccountId: destinationAccountId.present
        ? destinationAccountId.value
        : this.destinationAccountId,
    partyId: partyId.present ? partyId.value : this.partyId,
    dealId: dealId.present ? dealId.value : this.dealId,
    amountPaisa: amountPaisa ?? this.amountPaisa,
    paymentDate: paymentDate ?? this.paymentDate,
    notes: notes.present ? notes.value : this.notes,
    isReversed: isReversed ?? this.isReversed,
    reversalOfId: reversalOfId.present ? reversalOfId.value : this.reversalOfId,
    createdAt: createdAt ?? this.createdAt,
  );
  PaymentVoucher copyWithCompanion(PaymentVouchersCompanion data) {
    return PaymentVoucher(
      id: data.id.present ? data.id.value : this.id,
      operationId: data.operationId.present
          ? data.operationId.value
          : this.operationId,
      dealerId: data.dealerId.present ? data.dealerId.value : this.dealerId,
      voucherType: data.voucherType.present
          ? data.voucherType.value
          : this.voucherType,
      accountId: data.accountId.present ? data.accountId.value : this.accountId,
      destinationAccountId: data.destinationAccountId.present
          ? data.destinationAccountId.value
          : this.destinationAccountId,
      partyId: data.partyId.present ? data.partyId.value : this.partyId,
      dealId: data.dealId.present ? data.dealId.value : this.dealId,
      amountPaisa: data.amountPaisa.present
          ? data.amountPaisa.value
          : this.amountPaisa,
      paymentDate: data.paymentDate.present
          ? data.paymentDate.value
          : this.paymentDate,
      notes: data.notes.present ? data.notes.value : this.notes,
      isReversed: data.isReversed.present
          ? data.isReversed.value
          : this.isReversed,
      reversalOfId: data.reversalOfId.present
          ? data.reversalOfId.value
          : this.reversalOfId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PaymentVoucher(')
          ..write('id: $id, ')
          ..write('operationId: $operationId, ')
          ..write('dealerId: $dealerId, ')
          ..write('voucherType: $voucherType, ')
          ..write('accountId: $accountId, ')
          ..write('destinationAccountId: $destinationAccountId, ')
          ..write('partyId: $partyId, ')
          ..write('dealId: $dealId, ')
          ..write('amountPaisa: $amountPaisa, ')
          ..write('paymentDate: $paymentDate, ')
          ..write('notes: $notes, ')
          ..write('isReversed: $isReversed, ')
          ..write('reversalOfId: $reversalOfId, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    operationId,
    dealerId,
    voucherType,
    accountId,
    destinationAccountId,
    partyId,
    dealId,
    amountPaisa,
    paymentDate,
    notes,
    isReversed,
    reversalOfId,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PaymentVoucher &&
          other.id == this.id &&
          other.operationId == this.operationId &&
          other.dealerId == this.dealerId &&
          other.voucherType == this.voucherType &&
          other.accountId == this.accountId &&
          other.destinationAccountId == this.destinationAccountId &&
          other.partyId == this.partyId &&
          other.dealId == this.dealId &&
          other.amountPaisa == this.amountPaisa &&
          other.paymentDate == this.paymentDate &&
          other.notes == this.notes &&
          other.isReversed == this.isReversed &&
          other.reversalOfId == this.reversalOfId &&
          other.createdAt == this.createdAt);
}

class PaymentVouchersCompanion extends UpdateCompanion<PaymentVoucher> {
  final Value<String> id;
  final Value<String> operationId;
  final Value<String> dealerId;
  final Value<String> voucherType;
  final Value<String> accountId;
  final Value<String?> destinationAccountId;
  final Value<String?> partyId;
  final Value<String?> dealId;
  final Value<int> amountPaisa;
  final Value<String> paymentDate;
  final Value<String?> notes;
  final Value<bool> isReversed;
  final Value<String?> reversalOfId;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const PaymentVouchersCompanion({
    this.id = const Value.absent(),
    this.operationId = const Value.absent(),
    this.dealerId = const Value.absent(),
    this.voucherType = const Value.absent(),
    this.accountId = const Value.absent(),
    this.destinationAccountId = const Value.absent(),
    this.partyId = const Value.absent(),
    this.dealId = const Value.absent(),
    this.amountPaisa = const Value.absent(),
    this.paymentDate = const Value.absent(),
    this.notes = const Value.absent(),
    this.isReversed = const Value.absent(),
    this.reversalOfId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PaymentVouchersCompanion.insert({
    required String id,
    required String operationId,
    required String dealerId,
    required String voucherType,
    required String accountId,
    this.destinationAccountId = const Value.absent(),
    this.partyId = const Value.absent(),
    this.dealId = const Value.absent(),
    required int amountPaisa,
    required String paymentDate,
    this.notes = const Value.absent(),
    this.isReversed = const Value.absent(),
    this.reversalOfId = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       operationId = Value(operationId),
       dealerId = Value(dealerId),
       voucherType = Value(voucherType),
       accountId = Value(accountId),
       amountPaisa = Value(amountPaisa),
       paymentDate = Value(paymentDate),
       createdAt = Value(createdAt);
  static Insertable<PaymentVoucher> custom({
    Expression<String>? id,
    Expression<String>? operationId,
    Expression<String>? dealerId,
    Expression<String>? voucherType,
    Expression<String>? accountId,
    Expression<String>? destinationAccountId,
    Expression<String>? partyId,
    Expression<String>? dealId,
    Expression<int>? amountPaisa,
    Expression<String>? paymentDate,
    Expression<String>? notes,
    Expression<bool>? isReversed,
    Expression<String>? reversalOfId,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (operationId != null) 'operation_id': operationId,
      if (dealerId != null) 'dealer_id': dealerId,
      if (voucherType != null) 'voucher_type': voucherType,
      if (accountId != null) 'account_id': accountId,
      if (destinationAccountId != null)
        'destination_account_id': destinationAccountId,
      if (partyId != null) 'party_id': partyId,
      if (dealId != null) 'deal_id': dealId,
      if (amountPaisa != null) 'amount_paisa': amountPaisa,
      if (paymentDate != null) 'payment_date': paymentDate,
      if (notes != null) 'notes': notes,
      if (isReversed != null) 'is_reversed': isReversed,
      if (reversalOfId != null) 'reversal_of_id': reversalOfId,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PaymentVouchersCompanion copyWith({
    Value<String>? id,
    Value<String>? operationId,
    Value<String>? dealerId,
    Value<String>? voucherType,
    Value<String>? accountId,
    Value<String?>? destinationAccountId,
    Value<String?>? partyId,
    Value<String?>? dealId,
    Value<int>? amountPaisa,
    Value<String>? paymentDate,
    Value<String?>? notes,
    Value<bool>? isReversed,
    Value<String?>? reversalOfId,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return PaymentVouchersCompanion(
      id: id ?? this.id,
      operationId: operationId ?? this.operationId,
      dealerId: dealerId ?? this.dealerId,
      voucherType: voucherType ?? this.voucherType,
      accountId: accountId ?? this.accountId,
      destinationAccountId: destinationAccountId ?? this.destinationAccountId,
      partyId: partyId ?? this.partyId,
      dealId: dealId ?? this.dealId,
      amountPaisa: amountPaisa ?? this.amountPaisa,
      paymentDate: paymentDate ?? this.paymentDate,
      notes: notes ?? this.notes,
      isReversed: isReversed ?? this.isReversed,
      reversalOfId: reversalOfId ?? this.reversalOfId,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (operationId.present) {
      map['operation_id'] = Variable<String>(operationId.value);
    }
    if (dealerId.present) {
      map['dealer_id'] = Variable<String>(dealerId.value);
    }
    if (voucherType.present) {
      map['voucher_type'] = Variable<String>(voucherType.value);
    }
    if (accountId.present) {
      map['account_id'] = Variable<String>(accountId.value);
    }
    if (destinationAccountId.present) {
      map['destination_account_id'] = Variable<String>(
        destinationAccountId.value,
      );
    }
    if (partyId.present) {
      map['party_id'] = Variable<String>(partyId.value);
    }
    if (dealId.present) {
      map['deal_id'] = Variable<String>(dealId.value);
    }
    if (amountPaisa.present) {
      map['amount_paisa'] = Variable<int>(amountPaisa.value);
    }
    if (paymentDate.present) {
      map['payment_date'] = Variable<String>(paymentDate.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (isReversed.present) {
      map['is_reversed'] = Variable<bool>(isReversed.value);
    }
    if (reversalOfId.present) {
      map['reversal_of_id'] = Variable<String>(reversalOfId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PaymentVouchersCompanion(')
          ..write('id: $id, ')
          ..write('operationId: $operationId, ')
          ..write('dealerId: $dealerId, ')
          ..write('voucherType: $voucherType, ')
          ..write('accountId: $accountId, ')
          ..write('destinationAccountId: $destinationAccountId, ')
          ..write('partyId: $partyId, ')
          ..write('dealId: $dealId, ')
          ..write('amountPaisa: $amountPaisa, ')
          ..write('paymentDate: $paymentDate, ')
          ..write('notes: $notes, ')
          ..write('isReversed: $isReversed, ')
          ..write('reversalOfId: $reversalOfId, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ExpenseVouchersTable extends ExpenseVouchers
    with TableInfo<$ExpenseVouchersTable, ExpenseVoucher> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ExpenseVouchersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _operationIdMeta = const VerificationMeta(
    'operationId',
  );
  @override
  late final GeneratedColumn<String> operationId = GeneratedColumn<String>(
    'operation_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _dealerIdMeta = const VerificationMeta(
    'dealerId',
  );
  @override
  late final GeneratedColumn<String> dealerId = GeneratedColumn<String>(
    'dealer_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _accountIdMeta = const VerificationMeta(
    'accountId',
  );
  @override
  late final GeneratedColumn<String> accountId = GeneratedColumn<String>(
    'account_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES bank_accounts (id)',
    ),
  );
  static const VerificationMeta _settlementModeMeta = const VerificationMeta(
    'settlementMode',
  );
  @override
  late final GeneratedColumn<String> settlementMode = GeneratedColumn<String>(
    'settlement_mode',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('paid'),
  );
  static const VerificationMeta _payeePartyIdMeta = const VerificationMeta(
    'payeePartyId',
  );
  @override
  late final GeneratedColumn<String> payeePartyId = GeneratedColumn<String>(
    'payee_party_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES parties (id)',
    ),
  );
  static const VerificationMeta _totalAmountPaisaMeta = const VerificationMeta(
    'totalAmountPaisa',
  );
  @override
  late final GeneratedColumn<int> totalAmountPaisa = GeneratedColumn<int>(
    'total_amount_paisa',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _expenseDateMeta = const VerificationMeta(
    'expenseDate',
  );
  @override
  late final GeneratedColumn<String> expenseDate = GeneratedColumn<String>(
    'expense_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isReversedMeta = const VerificationMeta(
    'isReversed',
  );
  @override
  late final GeneratedColumn<bool> isReversed = GeneratedColumn<bool>(
    'is_reversed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_reversed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    operationId,
    dealerId,
    accountId,
    settlementMode,
    payeePartyId,
    totalAmountPaisa,
    expenseDate,
    description,
    isReversed,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'expense_vouchers';
  @override
  VerificationContext validateIntegrity(
    Insertable<ExpenseVoucher> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('operation_id')) {
      context.handle(
        _operationIdMeta,
        operationId.isAcceptableOrUnknown(
          data['operation_id']!,
          _operationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_operationIdMeta);
    }
    if (data.containsKey('dealer_id')) {
      context.handle(
        _dealerIdMeta,
        dealerId.isAcceptableOrUnknown(data['dealer_id']!, _dealerIdMeta),
      );
    } else if (isInserting) {
      context.missing(_dealerIdMeta);
    }
    if (data.containsKey('account_id')) {
      context.handle(
        _accountIdMeta,
        accountId.isAcceptableOrUnknown(data['account_id']!, _accountIdMeta),
      );
    }
    if (data.containsKey('settlement_mode')) {
      context.handle(
        _settlementModeMeta,
        settlementMode.isAcceptableOrUnknown(
          data['settlement_mode']!,
          _settlementModeMeta,
        ),
      );
    }
    if (data.containsKey('payee_party_id')) {
      context.handle(
        _payeePartyIdMeta,
        payeePartyId.isAcceptableOrUnknown(
          data['payee_party_id']!,
          _payeePartyIdMeta,
        ),
      );
    }
    if (data.containsKey('total_amount_paisa')) {
      context.handle(
        _totalAmountPaisaMeta,
        totalAmountPaisa.isAcceptableOrUnknown(
          data['total_amount_paisa']!,
          _totalAmountPaisaMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_totalAmountPaisaMeta);
    }
    if (data.containsKey('expense_date')) {
      context.handle(
        _expenseDateMeta,
        expenseDate.isAcceptableOrUnknown(
          data['expense_date']!,
          _expenseDateMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_expenseDateMeta);
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('is_reversed')) {
      context.handle(
        _isReversedMeta,
        isReversed.isAcceptableOrUnknown(data['is_reversed']!, _isReversedMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ExpenseVoucher map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ExpenseVoucher(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      operationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}operation_id'],
      )!,
      dealerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dealer_id'],
      )!,
      accountId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}account_id'],
      ),
      settlementMode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}settlement_mode'],
      )!,
      payeePartyId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payee_party_id'],
      ),
      totalAmountPaisa: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total_amount_paisa'],
      )!,
      expenseDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}expense_date'],
      )!,
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      ),
      isReversed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_reversed'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $ExpenseVouchersTable createAlias(String alias) {
    return $ExpenseVouchersTable(attachedDatabase, alias);
  }
}

class ExpenseVoucher extends DataClass implements Insertable<ExpenseVoucher> {
  final String id;
  final String operationId;
  final String dealerId;
  final String? accountId;
  final String settlementMode;
  final String? payeePartyId;
  final int totalAmountPaisa;
  final String expenseDate;
  final String? description;
  final bool isReversed;
  final DateTime createdAt;
  const ExpenseVoucher({
    required this.id,
    required this.operationId,
    required this.dealerId,
    this.accountId,
    required this.settlementMode,
    this.payeePartyId,
    required this.totalAmountPaisa,
    required this.expenseDate,
    this.description,
    required this.isReversed,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['operation_id'] = Variable<String>(operationId);
    map['dealer_id'] = Variable<String>(dealerId);
    if (!nullToAbsent || accountId != null) {
      map['account_id'] = Variable<String>(accountId);
    }
    map['settlement_mode'] = Variable<String>(settlementMode);
    if (!nullToAbsent || payeePartyId != null) {
      map['payee_party_id'] = Variable<String>(payeePartyId);
    }
    map['total_amount_paisa'] = Variable<int>(totalAmountPaisa);
    map['expense_date'] = Variable<String>(expenseDate);
    if (!nullToAbsent || description != null) {
      map['description'] = Variable<String>(description);
    }
    map['is_reversed'] = Variable<bool>(isReversed);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  ExpenseVouchersCompanion toCompanion(bool nullToAbsent) {
    return ExpenseVouchersCompanion(
      id: Value(id),
      operationId: Value(operationId),
      dealerId: Value(dealerId),
      accountId: accountId == null && nullToAbsent
          ? const Value.absent()
          : Value(accountId),
      settlementMode: Value(settlementMode),
      payeePartyId: payeePartyId == null && nullToAbsent
          ? const Value.absent()
          : Value(payeePartyId),
      totalAmountPaisa: Value(totalAmountPaisa),
      expenseDate: Value(expenseDate),
      description: description == null && nullToAbsent
          ? const Value.absent()
          : Value(description),
      isReversed: Value(isReversed),
      createdAt: Value(createdAt),
    );
  }

  factory ExpenseVoucher.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ExpenseVoucher(
      id: serializer.fromJson<String>(json['id']),
      operationId: serializer.fromJson<String>(json['operationId']),
      dealerId: serializer.fromJson<String>(json['dealerId']),
      accountId: serializer.fromJson<String?>(json['accountId']),
      settlementMode: serializer.fromJson<String>(json['settlementMode']),
      payeePartyId: serializer.fromJson<String?>(json['payeePartyId']),
      totalAmountPaisa: serializer.fromJson<int>(json['totalAmountPaisa']),
      expenseDate: serializer.fromJson<String>(json['expenseDate']),
      description: serializer.fromJson<String?>(json['description']),
      isReversed: serializer.fromJson<bool>(json['isReversed']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'operationId': serializer.toJson<String>(operationId),
      'dealerId': serializer.toJson<String>(dealerId),
      'accountId': serializer.toJson<String?>(accountId),
      'settlementMode': serializer.toJson<String>(settlementMode),
      'payeePartyId': serializer.toJson<String?>(payeePartyId),
      'totalAmountPaisa': serializer.toJson<int>(totalAmountPaisa),
      'expenseDate': serializer.toJson<String>(expenseDate),
      'description': serializer.toJson<String?>(description),
      'isReversed': serializer.toJson<bool>(isReversed),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  ExpenseVoucher copyWith({
    String? id,
    String? operationId,
    String? dealerId,
    Value<String?> accountId = const Value.absent(),
    String? settlementMode,
    Value<String?> payeePartyId = const Value.absent(),
    int? totalAmountPaisa,
    String? expenseDate,
    Value<String?> description = const Value.absent(),
    bool? isReversed,
    DateTime? createdAt,
  }) => ExpenseVoucher(
    id: id ?? this.id,
    operationId: operationId ?? this.operationId,
    dealerId: dealerId ?? this.dealerId,
    accountId: accountId.present ? accountId.value : this.accountId,
    settlementMode: settlementMode ?? this.settlementMode,
    payeePartyId: payeePartyId.present ? payeePartyId.value : this.payeePartyId,
    totalAmountPaisa: totalAmountPaisa ?? this.totalAmountPaisa,
    expenseDate: expenseDate ?? this.expenseDate,
    description: description.present ? description.value : this.description,
    isReversed: isReversed ?? this.isReversed,
    createdAt: createdAt ?? this.createdAt,
  );
  ExpenseVoucher copyWithCompanion(ExpenseVouchersCompanion data) {
    return ExpenseVoucher(
      id: data.id.present ? data.id.value : this.id,
      operationId: data.operationId.present
          ? data.operationId.value
          : this.operationId,
      dealerId: data.dealerId.present ? data.dealerId.value : this.dealerId,
      accountId: data.accountId.present ? data.accountId.value : this.accountId,
      settlementMode: data.settlementMode.present
          ? data.settlementMode.value
          : this.settlementMode,
      payeePartyId: data.payeePartyId.present
          ? data.payeePartyId.value
          : this.payeePartyId,
      totalAmountPaisa: data.totalAmountPaisa.present
          ? data.totalAmountPaisa.value
          : this.totalAmountPaisa,
      expenseDate: data.expenseDate.present
          ? data.expenseDate.value
          : this.expenseDate,
      description: data.description.present
          ? data.description.value
          : this.description,
      isReversed: data.isReversed.present
          ? data.isReversed.value
          : this.isReversed,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ExpenseVoucher(')
          ..write('id: $id, ')
          ..write('operationId: $operationId, ')
          ..write('dealerId: $dealerId, ')
          ..write('accountId: $accountId, ')
          ..write('settlementMode: $settlementMode, ')
          ..write('payeePartyId: $payeePartyId, ')
          ..write('totalAmountPaisa: $totalAmountPaisa, ')
          ..write('expenseDate: $expenseDate, ')
          ..write('description: $description, ')
          ..write('isReversed: $isReversed, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    operationId,
    dealerId,
    accountId,
    settlementMode,
    payeePartyId,
    totalAmountPaisa,
    expenseDate,
    description,
    isReversed,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ExpenseVoucher &&
          other.id == this.id &&
          other.operationId == this.operationId &&
          other.dealerId == this.dealerId &&
          other.accountId == this.accountId &&
          other.settlementMode == this.settlementMode &&
          other.payeePartyId == this.payeePartyId &&
          other.totalAmountPaisa == this.totalAmountPaisa &&
          other.expenseDate == this.expenseDate &&
          other.description == this.description &&
          other.isReversed == this.isReversed &&
          other.createdAt == this.createdAt);
}

class ExpenseVouchersCompanion extends UpdateCompanion<ExpenseVoucher> {
  final Value<String> id;
  final Value<String> operationId;
  final Value<String> dealerId;
  final Value<String?> accountId;
  final Value<String> settlementMode;
  final Value<String?> payeePartyId;
  final Value<int> totalAmountPaisa;
  final Value<String> expenseDate;
  final Value<String?> description;
  final Value<bool> isReversed;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const ExpenseVouchersCompanion({
    this.id = const Value.absent(),
    this.operationId = const Value.absent(),
    this.dealerId = const Value.absent(),
    this.accountId = const Value.absent(),
    this.settlementMode = const Value.absent(),
    this.payeePartyId = const Value.absent(),
    this.totalAmountPaisa = const Value.absent(),
    this.expenseDate = const Value.absent(),
    this.description = const Value.absent(),
    this.isReversed = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ExpenseVouchersCompanion.insert({
    required String id,
    required String operationId,
    required String dealerId,
    this.accountId = const Value.absent(),
    this.settlementMode = const Value.absent(),
    this.payeePartyId = const Value.absent(),
    required int totalAmountPaisa,
    required String expenseDate,
    this.description = const Value.absent(),
    this.isReversed = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       operationId = Value(operationId),
       dealerId = Value(dealerId),
       totalAmountPaisa = Value(totalAmountPaisa),
       expenseDate = Value(expenseDate),
       createdAt = Value(createdAt);
  static Insertable<ExpenseVoucher> custom({
    Expression<String>? id,
    Expression<String>? operationId,
    Expression<String>? dealerId,
    Expression<String>? accountId,
    Expression<String>? settlementMode,
    Expression<String>? payeePartyId,
    Expression<int>? totalAmountPaisa,
    Expression<String>? expenseDate,
    Expression<String>? description,
    Expression<bool>? isReversed,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (operationId != null) 'operation_id': operationId,
      if (dealerId != null) 'dealer_id': dealerId,
      if (accountId != null) 'account_id': accountId,
      if (settlementMode != null) 'settlement_mode': settlementMode,
      if (payeePartyId != null) 'payee_party_id': payeePartyId,
      if (totalAmountPaisa != null) 'total_amount_paisa': totalAmountPaisa,
      if (expenseDate != null) 'expense_date': expenseDate,
      if (description != null) 'description': description,
      if (isReversed != null) 'is_reversed': isReversed,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ExpenseVouchersCompanion copyWith({
    Value<String>? id,
    Value<String>? operationId,
    Value<String>? dealerId,
    Value<String?>? accountId,
    Value<String>? settlementMode,
    Value<String?>? payeePartyId,
    Value<int>? totalAmountPaisa,
    Value<String>? expenseDate,
    Value<String?>? description,
    Value<bool>? isReversed,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return ExpenseVouchersCompanion(
      id: id ?? this.id,
      operationId: operationId ?? this.operationId,
      dealerId: dealerId ?? this.dealerId,
      accountId: accountId ?? this.accountId,
      settlementMode: settlementMode ?? this.settlementMode,
      payeePartyId: payeePartyId ?? this.payeePartyId,
      totalAmountPaisa: totalAmountPaisa ?? this.totalAmountPaisa,
      expenseDate: expenseDate ?? this.expenseDate,
      description: description ?? this.description,
      isReversed: isReversed ?? this.isReversed,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (operationId.present) {
      map['operation_id'] = Variable<String>(operationId.value);
    }
    if (dealerId.present) {
      map['dealer_id'] = Variable<String>(dealerId.value);
    }
    if (accountId.present) {
      map['account_id'] = Variable<String>(accountId.value);
    }
    if (settlementMode.present) {
      map['settlement_mode'] = Variable<String>(settlementMode.value);
    }
    if (payeePartyId.present) {
      map['payee_party_id'] = Variable<String>(payeePartyId.value);
    }
    if (totalAmountPaisa.present) {
      map['total_amount_paisa'] = Variable<int>(totalAmountPaisa.value);
    }
    if (expenseDate.present) {
      map['expense_date'] = Variable<String>(expenseDate.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (isReversed.present) {
      map['is_reversed'] = Variable<bool>(isReversed.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ExpenseVouchersCompanion(')
          ..write('id: $id, ')
          ..write('operationId: $operationId, ')
          ..write('dealerId: $dealerId, ')
          ..write('accountId: $accountId, ')
          ..write('settlementMode: $settlementMode, ')
          ..write('payeePartyId: $payeePartyId, ')
          ..write('totalAmountPaisa: $totalAmountPaisa, ')
          ..write('expenseDate: $expenseDate, ')
          ..write('description: $description, ')
          ..write('isReversed: $isReversed, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ExpenseLinesTable extends ExpenseLines
    with TableInfo<$ExpenseLinesTable, ExpenseLine> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ExpenseLinesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _expenseVoucherIdMeta = const VerificationMeta(
    'expenseVoucherId',
  );
  @override
  late final GeneratedColumn<String> expenseVoucherId = GeneratedColumn<String>(
    'expense_voucher_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES expense_vouchers (id)',
    ),
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dealIdMeta = const VerificationMeta('dealId');
  @override
  late final GeneratedColumn<String> dealId = GeneratedColumn<String>(
    'deal_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES deals (id)',
    ),
  );
  static const VerificationMeta _amountPaisaMeta = const VerificationMeta(
    'amountPaisa',
  );
  @override
  late final GeneratedColumn<int> amountPaisa = GeneratedColumn<int>(
    'amount_paisa',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    expenseVoucherId,
    category,
    dealId,
    amountPaisa,
    notes,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'expense_lines';
  @override
  VerificationContext validateIntegrity(
    Insertable<ExpenseLine> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('expense_voucher_id')) {
      context.handle(
        _expenseVoucherIdMeta,
        expenseVoucherId.isAcceptableOrUnknown(
          data['expense_voucher_id']!,
          _expenseVoucherIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_expenseVoucherIdMeta);
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('deal_id')) {
      context.handle(
        _dealIdMeta,
        dealId.isAcceptableOrUnknown(data['deal_id']!, _dealIdMeta),
      );
    }
    if (data.containsKey('amount_paisa')) {
      context.handle(
        _amountPaisaMeta,
        amountPaisa.isAcceptableOrUnknown(
          data['amount_paisa']!,
          _amountPaisaMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_amountPaisaMeta);
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ExpenseLine map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ExpenseLine(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      expenseVoucherId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}expense_voucher_id'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      dealId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}deal_id'],
      ),
      amountPaisa: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}amount_paisa'],
      )!,
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      ),
    );
  }

  @override
  $ExpenseLinesTable createAlias(String alias) {
    return $ExpenseLinesTable(attachedDatabase, alias);
  }
}

class ExpenseLine extends DataClass implements Insertable<ExpenseLine> {
  final String id;
  final String expenseVoucherId;
  final String category;
  final String? dealId;
  final int amountPaisa;
  final String? notes;
  const ExpenseLine({
    required this.id,
    required this.expenseVoucherId,
    required this.category,
    this.dealId,
    required this.amountPaisa,
    this.notes,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['expense_voucher_id'] = Variable<String>(expenseVoucherId);
    map['category'] = Variable<String>(category);
    if (!nullToAbsent || dealId != null) {
      map['deal_id'] = Variable<String>(dealId);
    }
    map['amount_paisa'] = Variable<int>(amountPaisa);
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    return map;
  }

  ExpenseLinesCompanion toCompanion(bool nullToAbsent) {
    return ExpenseLinesCompanion(
      id: Value(id),
      expenseVoucherId: Value(expenseVoucherId),
      category: Value(category),
      dealId: dealId == null && nullToAbsent
          ? const Value.absent()
          : Value(dealId),
      amountPaisa: Value(amountPaisa),
      notes: notes == null && nullToAbsent
          ? const Value.absent()
          : Value(notes),
    );
  }

  factory ExpenseLine.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ExpenseLine(
      id: serializer.fromJson<String>(json['id']),
      expenseVoucherId: serializer.fromJson<String>(json['expenseVoucherId']),
      category: serializer.fromJson<String>(json['category']),
      dealId: serializer.fromJson<String?>(json['dealId']),
      amountPaisa: serializer.fromJson<int>(json['amountPaisa']),
      notes: serializer.fromJson<String?>(json['notes']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'expenseVoucherId': serializer.toJson<String>(expenseVoucherId),
      'category': serializer.toJson<String>(category),
      'dealId': serializer.toJson<String?>(dealId),
      'amountPaisa': serializer.toJson<int>(amountPaisa),
      'notes': serializer.toJson<String?>(notes),
    };
  }

  ExpenseLine copyWith({
    String? id,
    String? expenseVoucherId,
    String? category,
    Value<String?> dealId = const Value.absent(),
    int? amountPaisa,
    Value<String?> notes = const Value.absent(),
  }) => ExpenseLine(
    id: id ?? this.id,
    expenseVoucherId: expenseVoucherId ?? this.expenseVoucherId,
    category: category ?? this.category,
    dealId: dealId.present ? dealId.value : this.dealId,
    amountPaisa: amountPaisa ?? this.amountPaisa,
    notes: notes.present ? notes.value : this.notes,
  );
  ExpenseLine copyWithCompanion(ExpenseLinesCompanion data) {
    return ExpenseLine(
      id: data.id.present ? data.id.value : this.id,
      expenseVoucherId: data.expenseVoucherId.present
          ? data.expenseVoucherId.value
          : this.expenseVoucherId,
      category: data.category.present ? data.category.value : this.category,
      dealId: data.dealId.present ? data.dealId.value : this.dealId,
      amountPaisa: data.amountPaisa.present
          ? data.amountPaisa.value
          : this.amountPaisa,
      notes: data.notes.present ? data.notes.value : this.notes,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ExpenseLine(')
          ..write('id: $id, ')
          ..write('expenseVoucherId: $expenseVoucherId, ')
          ..write('category: $category, ')
          ..write('dealId: $dealId, ')
          ..write('amountPaisa: $amountPaisa, ')
          ..write('notes: $notes')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, expenseVoucherId, category, dealId, amountPaisa, notes);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ExpenseLine &&
          other.id == this.id &&
          other.expenseVoucherId == this.expenseVoucherId &&
          other.category == this.category &&
          other.dealId == this.dealId &&
          other.amountPaisa == this.amountPaisa &&
          other.notes == this.notes);
}

class ExpenseLinesCompanion extends UpdateCompanion<ExpenseLine> {
  final Value<String> id;
  final Value<String> expenseVoucherId;
  final Value<String> category;
  final Value<String?> dealId;
  final Value<int> amountPaisa;
  final Value<String?> notes;
  final Value<int> rowid;
  const ExpenseLinesCompanion({
    this.id = const Value.absent(),
    this.expenseVoucherId = const Value.absent(),
    this.category = const Value.absent(),
    this.dealId = const Value.absent(),
    this.amountPaisa = const Value.absent(),
    this.notes = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ExpenseLinesCompanion.insert({
    required String id,
    required String expenseVoucherId,
    required String category,
    this.dealId = const Value.absent(),
    required int amountPaisa,
    this.notes = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       expenseVoucherId = Value(expenseVoucherId),
       category = Value(category),
       amountPaisa = Value(amountPaisa);
  static Insertable<ExpenseLine> custom({
    Expression<String>? id,
    Expression<String>? expenseVoucherId,
    Expression<String>? category,
    Expression<String>? dealId,
    Expression<int>? amountPaisa,
    Expression<String>? notes,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (expenseVoucherId != null) 'expense_voucher_id': expenseVoucherId,
      if (category != null) 'category': category,
      if (dealId != null) 'deal_id': dealId,
      if (amountPaisa != null) 'amount_paisa': amountPaisa,
      if (notes != null) 'notes': notes,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ExpenseLinesCompanion copyWith({
    Value<String>? id,
    Value<String>? expenseVoucherId,
    Value<String>? category,
    Value<String?>? dealId,
    Value<int>? amountPaisa,
    Value<String?>? notes,
    Value<int>? rowid,
  }) {
    return ExpenseLinesCompanion(
      id: id ?? this.id,
      expenseVoucherId: expenseVoucherId ?? this.expenseVoucherId,
      category: category ?? this.category,
      dealId: dealId ?? this.dealId,
      amountPaisa: amountPaisa ?? this.amountPaisa,
      notes: notes ?? this.notes,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (expenseVoucherId.present) {
      map['expense_voucher_id'] = Variable<String>(expenseVoucherId.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (dealId.present) {
      map['deal_id'] = Variable<String>(dealId.value);
    }
    if (amountPaisa.present) {
      map['amount_paisa'] = Variable<int>(amountPaisa.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ExpenseLinesCompanion(')
          ..write('id: $id, ')
          ..write('expenseVoucherId: $expenseVoucherId, ')
          ..write('category: $category, ')
          ..write('dealId: $dealId, ')
          ..write('amountPaisa: $amountPaisa, ')
          ..write('notes: $notes, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $OwnerDrawingsTable extends OwnerDrawings
    with TableInfo<$OwnerDrawingsTable, OwnerDrawing> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OwnerDrawingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _operationIdMeta = const VerificationMeta(
    'operationId',
  );
  @override
  late final GeneratedColumn<String> operationId = GeneratedColumn<String>(
    'operation_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _dealerIdMeta = const VerificationMeta(
    'dealerId',
  );
  @override
  late final GeneratedColumn<String> dealerId = GeneratedColumn<String>(
    'dealer_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _accountIdMeta = const VerificationMeta(
    'accountId',
  );
  @override
  late final GeneratedColumn<String> accountId = GeneratedColumn<String>(
    'account_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES bank_accounts (id)',
    ),
  );
  static const VerificationMeta _amountPaisaMeta = const VerificationMeta(
    'amountPaisa',
  );
  @override
  late final GeneratedColumn<int> amountPaisa = GeneratedColumn<int>(
    'amount_paisa',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _drawingDateMeta = const VerificationMeta(
    'drawingDate',
  );
  @override
  late final GeneratedColumn<String> drawingDate = GeneratedColumn<String>(
    'drawing_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isReversedMeta = const VerificationMeta(
    'isReversed',
  );
  @override
  late final GeneratedColumn<bool> isReversed = GeneratedColumn<bool>(
    'is_reversed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_reversed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    operationId,
    dealerId,
    accountId,
    amountPaisa,
    drawingDate,
    notes,
    isReversed,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'owner_drawings';
  @override
  VerificationContext validateIntegrity(
    Insertable<OwnerDrawing> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('operation_id')) {
      context.handle(
        _operationIdMeta,
        operationId.isAcceptableOrUnknown(
          data['operation_id']!,
          _operationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_operationIdMeta);
    }
    if (data.containsKey('dealer_id')) {
      context.handle(
        _dealerIdMeta,
        dealerId.isAcceptableOrUnknown(data['dealer_id']!, _dealerIdMeta),
      );
    } else if (isInserting) {
      context.missing(_dealerIdMeta);
    }
    if (data.containsKey('account_id')) {
      context.handle(
        _accountIdMeta,
        accountId.isAcceptableOrUnknown(data['account_id']!, _accountIdMeta),
      );
    } else if (isInserting) {
      context.missing(_accountIdMeta);
    }
    if (data.containsKey('amount_paisa')) {
      context.handle(
        _amountPaisaMeta,
        amountPaisa.isAcceptableOrUnknown(
          data['amount_paisa']!,
          _amountPaisaMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_amountPaisaMeta);
    }
    if (data.containsKey('drawing_date')) {
      context.handle(
        _drawingDateMeta,
        drawingDate.isAcceptableOrUnknown(
          data['drawing_date']!,
          _drawingDateMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_drawingDateMeta);
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('is_reversed')) {
      context.handle(
        _isReversedMeta,
        isReversed.isAcceptableOrUnknown(data['is_reversed']!, _isReversedMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  OwnerDrawing map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OwnerDrawing(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      operationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}operation_id'],
      )!,
      dealerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dealer_id'],
      )!,
      accountId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}account_id'],
      )!,
      amountPaisa: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}amount_paisa'],
      )!,
      drawingDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}drawing_date'],
      )!,
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      ),
      isReversed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_reversed'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $OwnerDrawingsTable createAlias(String alias) {
    return $OwnerDrawingsTable(attachedDatabase, alias);
  }
}

class OwnerDrawing extends DataClass implements Insertable<OwnerDrawing> {
  final String id;
  final String operationId;
  final String dealerId;
  final String accountId;
  final int amountPaisa;
  final String drawingDate;
  final String? notes;
  final bool isReversed;
  final DateTime createdAt;
  const OwnerDrawing({
    required this.id,
    required this.operationId,
    required this.dealerId,
    required this.accountId,
    required this.amountPaisa,
    required this.drawingDate,
    this.notes,
    required this.isReversed,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['operation_id'] = Variable<String>(operationId);
    map['dealer_id'] = Variable<String>(dealerId);
    map['account_id'] = Variable<String>(accountId);
    map['amount_paisa'] = Variable<int>(amountPaisa);
    map['drawing_date'] = Variable<String>(drawingDate);
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    map['is_reversed'] = Variable<bool>(isReversed);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  OwnerDrawingsCompanion toCompanion(bool nullToAbsent) {
    return OwnerDrawingsCompanion(
      id: Value(id),
      operationId: Value(operationId),
      dealerId: Value(dealerId),
      accountId: Value(accountId),
      amountPaisa: Value(amountPaisa),
      drawingDate: Value(drawingDate),
      notes: notes == null && nullToAbsent
          ? const Value.absent()
          : Value(notes),
      isReversed: Value(isReversed),
      createdAt: Value(createdAt),
    );
  }

  factory OwnerDrawing.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OwnerDrawing(
      id: serializer.fromJson<String>(json['id']),
      operationId: serializer.fromJson<String>(json['operationId']),
      dealerId: serializer.fromJson<String>(json['dealerId']),
      accountId: serializer.fromJson<String>(json['accountId']),
      amountPaisa: serializer.fromJson<int>(json['amountPaisa']),
      drawingDate: serializer.fromJson<String>(json['drawingDate']),
      notes: serializer.fromJson<String?>(json['notes']),
      isReversed: serializer.fromJson<bool>(json['isReversed']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'operationId': serializer.toJson<String>(operationId),
      'dealerId': serializer.toJson<String>(dealerId),
      'accountId': serializer.toJson<String>(accountId),
      'amountPaisa': serializer.toJson<int>(amountPaisa),
      'drawingDate': serializer.toJson<String>(drawingDate),
      'notes': serializer.toJson<String?>(notes),
      'isReversed': serializer.toJson<bool>(isReversed),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  OwnerDrawing copyWith({
    String? id,
    String? operationId,
    String? dealerId,
    String? accountId,
    int? amountPaisa,
    String? drawingDate,
    Value<String?> notes = const Value.absent(),
    bool? isReversed,
    DateTime? createdAt,
  }) => OwnerDrawing(
    id: id ?? this.id,
    operationId: operationId ?? this.operationId,
    dealerId: dealerId ?? this.dealerId,
    accountId: accountId ?? this.accountId,
    amountPaisa: amountPaisa ?? this.amountPaisa,
    drawingDate: drawingDate ?? this.drawingDate,
    notes: notes.present ? notes.value : this.notes,
    isReversed: isReversed ?? this.isReversed,
    createdAt: createdAt ?? this.createdAt,
  );
  OwnerDrawing copyWithCompanion(OwnerDrawingsCompanion data) {
    return OwnerDrawing(
      id: data.id.present ? data.id.value : this.id,
      operationId: data.operationId.present
          ? data.operationId.value
          : this.operationId,
      dealerId: data.dealerId.present ? data.dealerId.value : this.dealerId,
      accountId: data.accountId.present ? data.accountId.value : this.accountId,
      amountPaisa: data.amountPaisa.present
          ? data.amountPaisa.value
          : this.amountPaisa,
      drawingDate: data.drawingDate.present
          ? data.drawingDate.value
          : this.drawingDate,
      notes: data.notes.present ? data.notes.value : this.notes,
      isReversed: data.isReversed.present
          ? data.isReversed.value
          : this.isReversed,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OwnerDrawing(')
          ..write('id: $id, ')
          ..write('operationId: $operationId, ')
          ..write('dealerId: $dealerId, ')
          ..write('accountId: $accountId, ')
          ..write('amountPaisa: $amountPaisa, ')
          ..write('drawingDate: $drawingDate, ')
          ..write('notes: $notes, ')
          ..write('isReversed: $isReversed, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    operationId,
    dealerId,
    accountId,
    amountPaisa,
    drawingDate,
    notes,
    isReversed,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OwnerDrawing &&
          other.id == this.id &&
          other.operationId == this.operationId &&
          other.dealerId == this.dealerId &&
          other.accountId == this.accountId &&
          other.amountPaisa == this.amountPaisa &&
          other.drawingDate == this.drawingDate &&
          other.notes == this.notes &&
          other.isReversed == this.isReversed &&
          other.createdAt == this.createdAt);
}

class OwnerDrawingsCompanion extends UpdateCompanion<OwnerDrawing> {
  final Value<String> id;
  final Value<String> operationId;
  final Value<String> dealerId;
  final Value<String> accountId;
  final Value<int> amountPaisa;
  final Value<String> drawingDate;
  final Value<String?> notes;
  final Value<bool> isReversed;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const OwnerDrawingsCompanion({
    this.id = const Value.absent(),
    this.operationId = const Value.absent(),
    this.dealerId = const Value.absent(),
    this.accountId = const Value.absent(),
    this.amountPaisa = const Value.absent(),
    this.drawingDate = const Value.absent(),
    this.notes = const Value.absent(),
    this.isReversed = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  OwnerDrawingsCompanion.insert({
    required String id,
    required String operationId,
    required String dealerId,
    required String accountId,
    required int amountPaisa,
    required String drawingDate,
    this.notes = const Value.absent(),
    this.isReversed = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       operationId = Value(operationId),
       dealerId = Value(dealerId),
       accountId = Value(accountId),
       amountPaisa = Value(amountPaisa),
       drawingDate = Value(drawingDate),
       createdAt = Value(createdAt);
  static Insertable<OwnerDrawing> custom({
    Expression<String>? id,
    Expression<String>? operationId,
    Expression<String>? dealerId,
    Expression<String>? accountId,
    Expression<int>? amountPaisa,
    Expression<String>? drawingDate,
    Expression<String>? notes,
    Expression<bool>? isReversed,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (operationId != null) 'operation_id': operationId,
      if (dealerId != null) 'dealer_id': dealerId,
      if (accountId != null) 'account_id': accountId,
      if (amountPaisa != null) 'amount_paisa': amountPaisa,
      if (drawingDate != null) 'drawing_date': drawingDate,
      if (notes != null) 'notes': notes,
      if (isReversed != null) 'is_reversed': isReversed,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  OwnerDrawingsCompanion copyWith({
    Value<String>? id,
    Value<String>? operationId,
    Value<String>? dealerId,
    Value<String>? accountId,
    Value<int>? amountPaisa,
    Value<String>? drawingDate,
    Value<String?>? notes,
    Value<bool>? isReversed,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return OwnerDrawingsCompanion(
      id: id ?? this.id,
      operationId: operationId ?? this.operationId,
      dealerId: dealerId ?? this.dealerId,
      accountId: accountId ?? this.accountId,
      amountPaisa: amountPaisa ?? this.amountPaisa,
      drawingDate: drawingDate ?? this.drawingDate,
      notes: notes ?? this.notes,
      isReversed: isReversed ?? this.isReversed,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (operationId.present) {
      map['operation_id'] = Variable<String>(operationId.value);
    }
    if (dealerId.present) {
      map['dealer_id'] = Variable<String>(dealerId.value);
    }
    if (accountId.present) {
      map['account_id'] = Variable<String>(accountId.value);
    }
    if (amountPaisa.present) {
      map['amount_paisa'] = Variable<int>(amountPaisa.value);
    }
    if (drawingDate.present) {
      map['drawing_date'] = Variable<String>(drawingDate.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (isReversed.present) {
      map['is_reversed'] = Variable<bool>(isReversed.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OwnerDrawingsCompanion(')
          ..write('id: $id, ')
          ..write('operationId: $operationId, ')
          ..write('dealerId: $dealerId, ')
          ..write('accountId: $accountId, ')
          ..write('amountPaisa: $amountPaisa, ')
          ..write('drawingDate: $drawingDate, ')
          ..write('notes: $notes, ')
          ..write('isReversed: $isReversed, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $JournalEntriesTable extends JournalEntries
    with TableInfo<$JournalEntriesTable, JournalEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $JournalEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _operationIdMeta = const VerificationMeta(
    'operationId',
  );
  @override
  late final GeneratedColumn<String> operationId = GeneratedColumn<String>(
    'operation_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _accountingDateMeta = const VerificationMeta(
    'accountingDate',
  );
  @override
  late final GeneratedColumn<String> accountingDate = GeneratedColumn<String>(
    'accounting_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _memoMeta = const VerificationMeta('memo');
  @override
  late final GeneratedColumn<String> memo = GeneratedColumn<String>(
    'memo',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _reversalOfEntryIdMeta = const VerificationMeta(
    'reversalOfEntryId',
  );
  @override
  late final GeneratedColumn<String> reversalOfEntryId =
      GeneratedColumn<String>(
        'reversal_of_entry_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _isReversedMeta = const VerificationMeta(
    'isReversed',
  );
  @override
  late final GeneratedColumn<bool> isReversed = GeneratedColumn<bool>(
    'is_reversed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_reversed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    operationId,
    accountingDate,
    memo,
    reversalOfEntryId,
    isReversed,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'journal_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<JournalEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('operation_id')) {
      context.handle(
        _operationIdMeta,
        operationId.isAcceptableOrUnknown(
          data['operation_id']!,
          _operationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_operationIdMeta);
    }
    if (data.containsKey('accounting_date')) {
      context.handle(
        _accountingDateMeta,
        accountingDate.isAcceptableOrUnknown(
          data['accounting_date']!,
          _accountingDateMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_accountingDateMeta);
    }
    if (data.containsKey('memo')) {
      context.handle(
        _memoMeta,
        memo.isAcceptableOrUnknown(data['memo']!, _memoMeta),
      );
    }
    if (data.containsKey('reversal_of_entry_id')) {
      context.handle(
        _reversalOfEntryIdMeta,
        reversalOfEntryId.isAcceptableOrUnknown(
          data['reversal_of_entry_id']!,
          _reversalOfEntryIdMeta,
        ),
      );
    }
    if (data.containsKey('is_reversed')) {
      context.handle(
        _isReversedMeta,
        isReversed.isAcceptableOrUnknown(data['is_reversed']!, _isReversedMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  JournalEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return JournalEntry(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      operationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}operation_id'],
      )!,
      accountingDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}accounting_date'],
      )!,
      memo: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}memo'],
      ),
      reversalOfEntryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reversal_of_entry_id'],
      ),
      isReversed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_reversed'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $JournalEntriesTable createAlias(String alias) {
    return $JournalEntriesTable(attachedDatabase, alias);
  }
}

class JournalEntry extends DataClass implements Insertable<JournalEntry> {
  final String id;
  final String operationId;
  final String accountingDate;
  final String? memo;
  final String? reversalOfEntryId;
  final bool isReversed;
  final DateTime createdAt;
  const JournalEntry({
    required this.id,
    required this.operationId,
    required this.accountingDate,
    this.memo,
    this.reversalOfEntryId,
    required this.isReversed,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['operation_id'] = Variable<String>(operationId);
    map['accounting_date'] = Variable<String>(accountingDate);
    if (!nullToAbsent || memo != null) {
      map['memo'] = Variable<String>(memo);
    }
    if (!nullToAbsent || reversalOfEntryId != null) {
      map['reversal_of_entry_id'] = Variable<String>(reversalOfEntryId);
    }
    map['is_reversed'] = Variable<bool>(isReversed);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  JournalEntriesCompanion toCompanion(bool nullToAbsent) {
    return JournalEntriesCompanion(
      id: Value(id),
      operationId: Value(operationId),
      accountingDate: Value(accountingDate),
      memo: memo == null && nullToAbsent ? const Value.absent() : Value(memo),
      reversalOfEntryId: reversalOfEntryId == null && nullToAbsent
          ? const Value.absent()
          : Value(reversalOfEntryId),
      isReversed: Value(isReversed),
      createdAt: Value(createdAt),
    );
  }

  factory JournalEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return JournalEntry(
      id: serializer.fromJson<String>(json['id']),
      operationId: serializer.fromJson<String>(json['operationId']),
      accountingDate: serializer.fromJson<String>(json['accountingDate']),
      memo: serializer.fromJson<String?>(json['memo']),
      reversalOfEntryId: serializer.fromJson<String?>(
        json['reversalOfEntryId'],
      ),
      isReversed: serializer.fromJson<bool>(json['isReversed']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'operationId': serializer.toJson<String>(operationId),
      'accountingDate': serializer.toJson<String>(accountingDate),
      'memo': serializer.toJson<String?>(memo),
      'reversalOfEntryId': serializer.toJson<String?>(reversalOfEntryId),
      'isReversed': serializer.toJson<bool>(isReversed),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  JournalEntry copyWith({
    String? id,
    String? operationId,
    String? accountingDate,
    Value<String?> memo = const Value.absent(),
    Value<String?> reversalOfEntryId = const Value.absent(),
    bool? isReversed,
    DateTime? createdAt,
  }) => JournalEntry(
    id: id ?? this.id,
    operationId: operationId ?? this.operationId,
    accountingDate: accountingDate ?? this.accountingDate,
    memo: memo.present ? memo.value : this.memo,
    reversalOfEntryId: reversalOfEntryId.present
        ? reversalOfEntryId.value
        : this.reversalOfEntryId,
    isReversed: isReversed ?? this.isReversed,
    createdAt: createdAt ?? this.createdAt,
  );
  JournalEntry copyWithCompanion(JournalEntriesCompanion data) {
    return JournalEntry(
      id: data.id.present ? data.id.value : this.id,
      operationId: data.operationId.present
          ? data.operationId.value
          : this.operationId,
      accountingDate: data.accountingDate.present
          ? data.accountingDate.value
          : this.accountingDate,
      memo: data.memo.present ? data.memo.value : this.memo,
      reversalOfEntryId: data.reversalOfEntryId.present
          ? data.reversalOfEntryId.value
          : this.reversalOfEntryId,
      isReversed: data.isReversed.present
          ? data.isReversed.value
          : this.isReversed,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('JournalEntry(')
          ..write('id: $id, ')
          ..write('operationId: $operationId, ')
          ..write('accountingDate: $accountingDate, ')
          ..write('memo: $memo, ')
          ..write('reversalOfEntryId: $reversalOfEntryId, ')
          ..write('isReversed: $isReversed, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    operationId,
    accountingDate,
    memo,
    reversalOfEntryId,
    isReversed,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is JournalEntry &&
          other.id == this.id &&
          other.operationId == this.operationId &&
          other.accountingDate == this.accountingDate &&
          other.memo == this.memo &&
          other.reversalOfEntryId == this.reversalOfEntryId &&
          other.isReversed == this.isReversed &&
          other.createdAt == this.createdAt);
}

class JournalEntriesCompanion extends UpdateCompanion<JournalEntry> {
  final Value<String> id;
  final Value<String> operationId;
  final Value<String> accountingDate;
  final Value<String?> memo;
  final Value<String?> reversalOfEntryId;
  final Value<bool> isReversed;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const JournalEntriesCompanion({
    this.id = const Value.absent(),
    this.operationId = const Value.absent(),
    this.accountingDate = const Value.absent(),
    this.memo = const Value.absent(),
    this.reversalOfEntryId = const Value.absent(),
    this.isReversed = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  JournalEntriesCompanion.insert({
    required String id,
    required String operationId,
    required String accountingDate,
    this.memo = const Value.absent(),
    this.reversalOfEntryId = const Value.absent(),
    this.isReversed = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       operationId = Value(operationId),
       accountingDate = Value(accountingDate),
       createdAt = Value(createdAt);
  static Insertable<JournalEntry> custom({
    Expression<String>? id,
    Expression<String>? operationId,
    Expression<String>? accountingDate,
    Expression<String>? memo,
    Expression<String>? reversalOfEntryId,
    Expression<bool>? isReversed,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (operationId != null) 'operation_id': operationId,
      if (accountingDate != null) 'accounting_date': accountingDate,
      if (memo != null) 'memo': memo,
      if (reversalOfEntryId != null) 'reversal_of_entry_id': reversalOfEntryId,
      if (isReversed != null) 'is_reversed': isReversed,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  JournalEntriesCompanion copyWith({
    Value<String>? id,
    Value<String>? operationId,
    Value<String>? accountingDate,
    Value<String?>? memo,
    Value<String?>? reversalOfEntryId,
    Value<bool>? isReversed,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return JournalEntriesCompanion(
      id: id ?? this.id,
      operationId: operationId ?? this.operationId,
      accountingDate: accountingDate ?? this.accountingDate,
      memo: memo ?? this.memo,
      reversalOfEntryId: reversalOfEntryId ?? this.reversalOfEntryId,
      isReversed: isReversed ?? this.isReversed,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (operationId.present) {
      map['operation_id'] = Variable<String>(operationId.value);
    }
    if (accountingDate.present) {
      map['accounting_date'] = Variable<String>(accountingDate.value);
    }
    if (memo.present) {
      map['memo'] = Variable<String>(memo.value);
    }
    if (reversalOfEntryId.present) {
      map['reversal_of_entry_id'] = Variable<String>(reversalOfEntryId.value);
    }
    if (isReversed.present) {
      map['is_reversed'] = Variable<bool>(isReversed.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('JournalEntriesCompanion(')
          ..write('id: $id, ')
          ..write('operationId: $operationId, ')
          ..write('accountingDate: $accountingDate, ')
          ..write('memo: $memo, ')
          ..write('reversalOfEntryId: $reversalOfEntryId, ')
          ..write('isReversed: $isReversed, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $JournalLinesTable extends JournalLines
    with TableInfo<$JournalLinesTable, JournalLine> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $JournalLinesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entryIdMeta = const VerificationMeta(
    'entryId',
  );
  @override
  late final GeneratedColumn<String> entryId = GeneratedColumn<String>(
    'entry_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES journal_entries (id)',
    ),
  );
  static const VerificationMeta _accountIdMeta = const VerificationMeta(
    'accountId',
  );
  @override
  late final GeneratedColumn<String> accountId = GeneratedColumn<String>(
    'account_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES bank_accounts (id)',
    ),
  );
  static const VerificationMeta _partyIdMeta = const VerificationMeta(
    'partyId',
  );
  @override
  late final GeneratedColumn<String> partyId = GeneratedColumn<String>(
    'party_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES parties (id)',
    ),
  );
  static const VerificationMeta _accountTypeMeta = const VerificationMeta(
    'accountType',
  );
  @override
  late final GeneratedColumn<String> accountType = GeneratedColumn<String>(
    'account_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _debitPaisaMeta = const VerificationMeta(
    'debitPaisa',
  );
  @override
  late final GeneratedColumn<int> debitPaisa = GeneratedColumn<int>(
    'debit_paisa',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _creditPaisaMeta = const VerificationMeta(
    'creditPaisa',
  );
  @override
  late final GeneratedColumn<int> creditPaisa = GeneratedColumn<int>(
    'credit_paisa',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _memoMeta = const VerificationMeta('memo');
  @override
  late final GeneratedColumn<String> memo = GeneratedColumn<String>(
    'memo',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    entryId,
    accountId,
    partyId,
    accountType,
    debitPaisa,
    creditPaisa,
    memo,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'journal_lines';
  @override
  VerificationContext validateIntegrity(
    Insertable<JournalLine> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('entry_id')) {
      context.handle(
        _entryIdMeta,
        entryId.isAcceptableOrUnknown(data['entry_id']!, _entryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_entryIdMeta);
    }
    if (data.containsKey('account_id')) {
      context.handle(
        _accountIdMeta,
        accountId.isAcceptableOrUnknown(data['account_id']!, _accountIdMeta),
      );
    }
    if (data.containsKey('party_id')) {
      context.handle(
        _partyIdMeta,
        partyId.isAcceptableOrUnknown(data['party_id']!, _partyIdMeta),
      );
    }
    if (data.containsKey('account_type')) {
      context.handle(
        _accountTypeMeta,
        accountType.isAcceptableOrUnknown(
          data['account_type']!,
          _accountTypeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_accountTypeMeta);
    }
    if (data.containsKey('debit_paisa')) {
      context.handle(
        _debitPaisaMeta,
        debitPaisa.isAcceptableOrUnknown(data['debit_paisa']!, _debitPaisaMeta),
      );
    }
    if (data.containsKey('credit_paisa')) {
      context.handle(
        _creditPaisaMeta,
        creditPaisa.isAcceptableOrUnknown(
          data['credit_paisa']!,
          _creditPaisaMeta,
        ),
      );
    }
    if (data.containsKey('memo')) {
      context.handle(
        _memoMeta,
        memo.isAcceptableOrUnknown(data['memo']!, _memoMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  JournalLine map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return JournalLine(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      entryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entry_id'],
      )!,
      accountId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}account_id'],
      ),
      partyId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}party_id'],
      ),
      accountType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}account_type'],
      )!,
      debitPaisa: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}debit_paisa'],
      )!,
      creditPaisa: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}credit_paisa'],
      )!,
      memo: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}memo'],
      ),
    );
  }

  @override
  $JournalLinesTable createAlias(String alias) {
    return $JournalLinesTable(attachedDatabase, alias);
  }
}

class JournalLine extends DataClass implements Insertable<JournalLine> {
  final String id;
  final String entryId;
  final String? accountId;
  final String? partyId;
  final String accountType;
  final int debitPaisa;
  final int creditPaisa;
  final String? memo;
  const JournalLine({
    required this.id,
    required this.entryId,
    this.accountId,
    this.partyId,
    required this.accountType,
    required this.debitPaisa,
    required this.creditPaisa,
    this.memo,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['entry_id'] = Variable<String>(entryId);
    if (!nullToAbsent || accountId != null) {
      map['account_id'] = Variable<String>(accountId);
    }
    if (!nullToAbsent || partyId != null) {
      map['party_id'] = Variable<String>(partyId);
    }
    map['account_type'] = Variable<String>(accountType);
    map['debit_paisa'] = Variable<int>(debitPaisa);
    map['credit_paisa'] = Variable<int>(creditPaisa);
    if (!nullToAbsent || memo != null) {
      map['memo'] = Variable<String>(memo);
    }
    return map;
  }

  JournalLinesCompanion toCompanion(bool nullToAbsent) {
    return JournalLinesCompanion(
      id: Value(id),
      entryId: Value(entryId),
      accountId: accountId == null && nullToAbsent
          ? const Value.absent()
          : Value(accountId),
      partyId: partyId == null && nullToAbsent
          ? const Value.absent()
          : Value(partyId),
      accountType: Value(accountType),
      debitPaisa: Value(debitPaisa),
      creditPaisa: Value(creditPaisa),
      memo: memo == null && nullToAbsent ? const Value.absent() : Value(memo),
    );
  }

  factory JournalLine.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return JournalLine(
      id: serializer.fromJson<String>(json['id']),
      entryId: serializer.fromJson<String>(json['entryId']),
      accountId: serializer.fromJson<String?>(json['accountId']),
      partyId: serializer.fromJson<String?>(json['partyId']),
      accountType: serializer.fromJson<String>(json['accountType']),
      debitPaisa: serializer.fromJson<int>(json['debitPaisa']),
      creditPaisa: serializer.fromJson<int>(json['creditPaisa']),
      memo: serializer.fromJson<String?>(json['memo']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'entryId': serializer.toJson<String>(entryId),
      'accountId': serializer.toJson<String?>(accountId),
      'partyId': serializer.toJson<String?>(partyId),
      'accountType': serializer.toJson<String>(accountType),
      'debitPaisa': serializer.toJson<int>(debitPaisa),
      'creditPaisa': serializer.toJson<int>(creditPaisa),
      'memo': serializer.toJson<String?>(memo),
    };
  }

  JournalLine copyWith({
    String? id,
    String? entryId,
    Value<String?> accountId = const Value.absent(),
    Value<String?> partyId = const Value.absent(),
    String? accountType,
    int? debitPaisa,
    int? creditPaisa,
    Value<String?> memo = const Value.absent(),
  }) => JournalLine(
    id: id ?? this.id,
    entryId: entryId ?? this.entryId,
    accountId: accountId.present ? accountId.value : this.accountId,
    partyId: partyId.present ? partyId.value : this.partyId,
    accountType: accountType ?? this.accountType,
    debitPaisa: debitPaisa ?? this.debitPaisa,
    creditPaisa: creditPaisa ?? this.creditPaisa,
    memo: memo.present ? memo.value : this.memo,
  );
  JournalLine copyWithCompanion(JournalLinesCompanion data) {
    return JournalLine(
      id: data.id.present ? data.id.value : this.id,
      entryId: data.entryId.present ? data.entryId.value : this.entryId,
      accountId: data.accountId.present ? data.accountId.value : this.accountId,
      partyId: data.partyId.present ? data.partyId.value : this.partyId,
      accountType: data.accountType.present
          ? data.accountType.value
          : this.accountType,
      debitPaisa: data.debitPaisa.present
          ? data.debitPaisa.value
          : this.debitPaisa,
      creditPaisa: data.creditPaisa.present
          ? data.creditPaisa.value
          : this.creditPaisa,
      memo: data.memo.present ? data.memo.value : this.memo,
    );
  }

  @override
  String toString() {
    return (StringBuffer('JournalLine(')
          ..write('id: $id, ')
          ..write('entryId: $entryId, ')
          ..write('accountId: $accountId, ')
          ..write('partyId: $partyId, ')
          ..write('accountType: $accountType, ')
          ..write('debitPaisa: $debitPaisa, ')
          ..write('creditPaisa: $creditPaisa, ')
          ..write('memo: $memo')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    entryId,
    accountId,
    partyId,
    accountType,
    debitPaisa,
    creditPaisa,
    memo,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is JournalLine &&
          other.id == this.id &&
          other.entryId == this.entryId &&
          other.accountId == this.accountId &&
          other.partyId == this.partyId &&
          other.accountType == this.accountType &&
          other.debitPaisa == this.debitPaisa &&
          other.creditPaisa == this.creditPaisa &&
          other.memo == this.memo);
}

class JournalLinesCompanion extends UpdateCompanion<JournalLine> {
  final Value<String> id;
  final Value<String> entryId;
  final Value<String?> accountId;
  final Value<String?> partyId;
  final Value<String> accountType;
  final Value<int> debitPaisa;
  final Value<int> creditPaisa;
  final Value<String?> memo;
  final Value<int> rowid;
  const JournalLinesCompanion({
    this.id = const Value.absent(),
    this.entryId = const Value.absent(),
    this.accountId = const Value.absent(),
    this.partyId = const Value.absent(),
    this.accountType = const Value.absent(),
    this.debitPaisa = const Value.absent(),
    this.creditPaisa = const Value.absent(),
    this.memo = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  JournalLinesCompanion.insert({
    required String id,
    required String entryId,
    this.accountId = const Value.absent(),
    this.partyId = const Value.absent(),
    required String accountType,
    this.debitPaisa = const Value.absent(),
    this.creditPaisa = const Value.absent(),
    this.memo = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       entryId = Value(entryId),
       accountType = Value(accountType);
  static Insertable<JournalLine> custom({
    Expression<String>? id,
    Expression<String>? entryId,
    Expression<String>? accountId,
    Expression<String>? partyId,
    Expression<String>? accountType,
    Expression<int>? debitPaisa,
    Expression<int>? creditPaisa,
    Expression<String>? memo,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (entryId != null) 'entry_id': entryId,
      if (accountId != null) 'account_id': accountId,
      if (partyId != null) 'party_id': partyId,
      if (accountType != null) 'account_type': accountType,
      if (debitPaisa != null) 'debit_paisa': debitPaisa,
      if (creditPaisa != null) 'credit_paisa': creditPaisa,
      if (memo != null) 'memo': memo,
      if (rowid != null) 'rowid': rowid,
    });
  }

  JournalLinesCompanion copyWith({
    Value<String>? id,
    Value<String>? entryId,
    Value<String?>? accountId,
    Value<String?>? partyId,
    Value<String>? accountType,
    Value<int>? debitPaisa,
    Value<int>? creditPaisa,
    Value<String?>? memo,
    Value<int>? rowid,
  }) {
    return JournalLinesCompanion(
      id: id ?? this.id,
      entryId: entryId ?? this.entryId,
      accountId: accountId ?? this.accountId,
      partyId: partyId ?? this.partyId,
      accountType: accountType ?? this.accountType,
      debitPaisa: debitPaisa ?? this.debitPaisa,
      creditPaisa: creditPaisa ?? this.creditPaisa,
      memo: memo ?? this.memo,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (entryId.present) {
      map['entry_id'] = Variable<String>(entryId.value);
    }
    if (accountId.present) {
      map['account_id'] = Variable<String>(accountId.value);
    }
    if (partyId.present) {
      map['party_id'] = Variable<String>(partyId.value);
    }
    if (accountType.present) {
      map['account_type'] = Variable<String>(accountType.value);
    }
    if (debitPaisa.present) {
      map['debit_paisa'] = Variable<int>(debitPaisa.value);
    }
    if (creditPaisa.present) {
      map['credit_paisa'] = Variable<int>(creditPaisa.value);
    }
    if (memo.present) {
      map['memo'] = Variable<String>(memo.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('JournalLinesCompanion(')
          ..write('id: $id, ')
          ..write('entryId: $entryId, ')
          ..write('accountId: $accountId, ')
          ..write('partyId: $partyId, ')
          ..write('accountType: $accountType, ')
          ..write('debitPaisa: $debitPaisa, ')
          ..write('creditPaisa: $creditPaisa, ')
          ..write('memo: $memo, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncOutboxTable extends SyncOutbox
    with TableInfo<$SyncOutboxTable, SyncOutboxData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncOutboxTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _operationIdMeta = const VerificationMeta(
    'operationId',
  );
  @override
  late final GeneratedColumn<String> operationId = GeneratedColumn<String>(
    'operation_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _aggregateTypeMeta = const VerificationMeta(
    'aggregateType',
  );
  @override
  late final GeneratedColumn<String> aggregateType = GeneratedColumn<String>(
    'aggregate_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _aggregateIdMeta = const VerificationMeta(
    'aggregateId',
  );
  @override
  late final GeneratedColumn<String> aggregateId = GeneratedColumn<String>(
    'aggregate_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _eventTypeMeta = const VerificationMeta(
    'eventType',
  );
  @override
  late final GeneratedColumn<String> eventType = GeneratedColumn<String>(
    'event_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadHashMeta = const VerificationMeta(
    'payloadHash',
  );
  @override
  late final GeneratedColumn<String> payloadHash = GeneratedColumn<String>(
    'payload_hash',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('pending'),
  );
  static const VerificationMeta _retryCountMeta = const VerificationMeta(
    'retryCount',
  );
  @override
  late final GeneratedColumn<int> retryCount = GeneratedColumn<int>(
    'retry_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastErrorMeta = const VerificationMeta(
    'lastError',
  );
  @override
  late final GeneratedColumn<String> lastError = GeneratedColumn<String>(
    'last_error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _nextRetryAtMeta = const VerificationMeta(
    'nextRetryAt',
  );
  @override
  late final GeneratedColumn<DateTime> nextRetryAt = GeneratedColumn<DateTime>(
    'next_retry_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dealerIdMeta = const VerificationMeta(
    'dealerId',
  );
  @override
  late final GeneratedColumn<String> dealerId = GeneratedColumn<String>(
    'dealer_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _schemaVersionMeta = const VerificationMeta(
    'schemaVersion',
  );
  @override
  late final GeneratedColumn<int> schemaVersion = GeneratedColumn<int>(
    'schema_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _syncedAtMeta = const VerificationMeta(
    'syncedAt',
  );
  @override
  late final GeneratedColumn<DateTime> syncedAt = GeneratedColumn<DateTime>(
    'synced_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _remoteCommitIdMeta = const VerificationMeta(
    'remoteCommitId',
  );
  @override
  late final GeneratedColumn<String> remoteCommitId = GeneratedColumn<String>(
    'remote_commit_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _remoteAckJsonMeta = const VerificationMeta(
    'remoteAckJson',
  );
  @override
  late final GeneratedColumn<String> remoteAckJson = GeneratedColumn<String>(
    'remote_ack_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    operationId,
    aggregateType,
    aggregateId,
    eventType,
    payloadJson,
    payloadHash,
    status,
    retryCount,
    lastError,
    nextRetryAt,
    dealerId,
    deviceId,
    schemaVersion,
    createdAt,
    syncedAt,
    remoteCommitId,
    remoteAckJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_outbox';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncOutboxData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('operation_id')) {
      context.handle(
        _operationIdMeta,
        operationId.isAcceptableOrUnknown(
          data['operation_id']!,
          _operationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_operationIdMeta);
    }
    if (data.containsKey('aggregate_type')) {
      context.handle(
        _aggregateTypeMeta,
        aggregateType.isAcceptableOrUnknown(
          data['aggregate_type']!,
          _aggregateTypeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_aggregateTypeMeta);
    }
    if (data.containsKey('aggregate_id')) {
      context.handle(
        _aggregateIdMeta,
        aggregateId.isAcceptableOrUnknown(
          data['aggregate_id']!,
          _aggregateIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_aggregateIdMeta);
    }
    if (data.containsKey('event_type')) {
      context.handle(
        _eventTypeMeta,
        eventType.isAcceptableOrUnknown(data['event_type']!, _eventTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_eventTypeMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('payload_hash')) {
      context.handle(
        _payloadHashMeta,
        payloadHash.isAcceptableOrUnknown(
          data['payload_hash']!,
          _payloadHashMeta,
        ),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('retry_count')) {
      context.handle(
        _retryCountMeta,
        retryCount.isAcceptableOrUnknown(data['retry_count']!, _retryCountMeta),
      );
    }
    if (data.containsKey('last_error')) {
      context.handle(
        _lastErrorMeta,
        lastError.isAcceptableOrUnknown(data['last_error']!, _lastErrorMeta),
      );
    }
    if (data.containsKey('next_retry_at')) {
      context.handle(
        _nextRetryAtMeta,
        nextRetryAt.isAcceptableOrUnknown(
          data['next_retry_at']!,
          _nextRetryAtMeta,
        ),
      );
    }
    if (data.containsKey('dealer_id')) {
      context.handle(
        _dealerIdMeta,
        dealerId.isAcceptableOrUnknown(data['dealer_id']!, _dealerIdMeta),
      );
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    }
    if (data.containsKey('schema_version')) {
      context.handle(
        _schemaVersionMeta,
        schemaVersion.isAcceptableOrUnknown(
          data['schema_version']!,
          _schemaVersionMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('synced_at')) {
      context.handle(
        _syncedAtMeta,
        syncedAt.isAcceptableOrUnknown(data['synced_at']!, _syncedAtMeta),
      );
    }
    if (data.containsKey('remote_commit_id')) {
      context.handle(
        _remoteCommitIdMeta,
        remoteCommitId.isAcceptableOrUnknown(
          data['remote_commit_id']!,
          _remoteCommitIdMeta,
        ),
      );
    }
    if (data.containsKey('remote_ack_json')) {
      context.handle(
        _remoteAckJsonMeta,
        remoteAckJson.isAcceptableOrUnknown(
          data['remote_ack_json']!,
          _remoteAckJsonMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SyncOutboxData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncOutboxData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      operationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}operation_id'],
      )!,
      aggregateType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}aggregate_type'],
      )!,
      aggregateId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}aggregate_id'],
      )!,
      eventType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}event_type'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      payloadHash: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_hash'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      retryCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}retry_count'],
      )!,
      lastError: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_error'],
      ),
      nextRetryAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}next_retry_at'],
      ),
      dealerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dealer_id'],
      ),
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      ),
      schemaVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}schema_version'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      syncedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}synced_at'],
      ),
      remoteCommitId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}remote_commit_id'],
      ),
      remoteAckJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}remote_ack_json'],
      ),
    );
  }

  @override
  $SyncOutboxTable createAlias(String alias) {
    return $SyncOutboxTable(attachedDatabase, alias);
  }
}

class SyncOutboxData extends DataClass implements Insertable<SyncOutboxData> {
  final String id;
  final String operationId;
  final String aggregateType;
  final String aggregateId;
  final String eventType;
  final String payloadJson;
  final String payloadHash;
  final String status;
  final int retryCount;
  final String? lastError;
  final DateTime? nextRetryAt;
  final String? dealerId;
  final String? deviceId;
  final int schemaVersion;
  final DateTime createdAt;
  final DateTime? syncedAt;
  final String? remoteCommitId;
  final String? remoteAckJson;
  const SyncOutboxData({
    required this.id,
    required this.operationId,
    required this.aggregateType,
    required this.aggregateId,
    required this.eventType,
    required this.payloadJson,
    required this.payloadHash,
    required this.status,
    required this.retryCount,
    this.lastError,
    this.nextRetryAt,
    this.dealerId,
    this.deviceId,
    required this.schemaVersion,
    required this.createdAt,
    this.syncedAt,
    this.remoteCommitId,
    this.remoteAckJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['operation_id'] = Variable<String>(operationId);
    map['aggregate_type'] = Variable<String>(aggregateType);
    map['aggregate_id'] = Variable<String>(aggregateId);
    map['event_type'] = Variable<String>(eventType);
    map['payload_json'] = Variable<String>(payloadJson);
    map['payload_hash'] = Variable<String>(payloadHash);
    map['status'] = Variable<String>(status);
    map['retry_count'] = Variable<int>(retryCount);
    if (!nullToAbsent || lastError != null) {
      map['last_error'] = Variable<String>(lastError);
    }
    if (!nullToAbsent || nextRetryAt != null) {
      map['next_retry_at'] = Variable<DateTime>(nextRetryAt);
    }
    if (!nullToAbsent || dealerId != null) {
      map['dealer_id'] = Variable<String>(dealerId);
    }
    if (!nullToAbsent || deviceId != null) {
      map['device_id'] = Variable<String>(deviceId);
    }
    map['schema_version'] = Variable<int>(schemaVersion);
    map['created_at'] = Variable<DateTime>(createdAt);
    if (!nullToAbsent || syncedAt != null) {
      map['synced_at'] = Variable<DateTime>(syncedAt);
    }
    if (!nullToAbsent || remoteCommitId != null) {
      map['remote_commit_id'] = Variable<String>(remoteCommitId);
    }
    if (!nullToAbsent || remoteAckJson != null) {
      map['remote_ack_json'] = Variable<String>(remoteAckJson);
    }
    return map;
  }

  SyncOutboxCompanion toCompanion(bool nullToAbsent) {
    return SyncOutboxCompanion(
      id: Value(id),
      operationId: Value(operationId),
      aggregateType: Value(aggregateType),
      aggregateId: Value(aggregateId),
      eventType: Value(eventType),
      payloadJson: Value(payloadJson),
      payloadHash: Value(payloadHash),
      status: Value(status),
      retryCount: Value(retryCount),
      lastError: lastError == null && nullToAbsent
          ? const Value.absent()
          : Value(lastError),
      nextRetryAt: nextRetryAt == null && nullToAbsent
          ? const Value.absent()
          : Value(nextRetryAt),
      dealerId: dealerId == null && nullToAbsent
          ? const Value.absent()
          : Value(dealerId),
      deviceId: deviceId == null && nullToAbsent
          ? const Value.absent()
          : Value(deviceId),
      schemaVersion: Value(schemaVersion),
      createdAt: Value(createdAt),
      syncedAt: syncedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(syncedAt),
      remoteCommitId: remoteCommitId == null && nullToAbsent
          ? const Value.absent()
          : Value(remoteCommitId),
      remoteAckJson: remoteAckJson == null && nullToAbsent
          ? const Value.absent()
          : Value(remoteAckJson),
    );
  }

  factory SyncOutboxData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncOutboxData(
      id: serializer.fromJson<String>(json['id']),
      operationId: serializer.fromJson<String>(json['operationId']),
      aggregateType: serializer.fromJson<String>(json['aggregateType']),
      aggregateId: serializer.fromJson<String>(json['aggregateId']),
      eventType: serializer.fromJson<String>(json['eventType']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      payloadHash: serializer.fromJson<String>(json['payloadHash']),
      status: serializer.fromJson<String>(json['status']),
      retryCount: serializer.fromJson<int>(json['retryCount']),
      lastError: serializer.fromJson<String?>(json['lastError']),
      nextRetryAt: serializer.fromJson<DateTime?>(json['nextRetryAt']),
      dealerId: serializer.fromJson<String?>(json['dealerId']),
      deviceId: serializer.fromJson<String?>(json['deviceId']),
      schemaVersion: serializer.fromJson<int>(json['schemaVersion']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      syncedAt: serializer.fromJson<DateTime?>(json['syncedAt']),
      remoteCommitId: serializer.fromJson<String?>(json['remoteCommitId']),
      remoteAckJson: serializer.fromJson<String?>(json['remoteAckJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'operationId': serializer.toJson<String>(operationId),
      'aggregateType': serializer.toJson<String>(aggregateType),
      'aggregateId': serializer.toJson<String>(aggregateId),
      'eventType': serializer.toJson<String>(eventType),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'payloadHash': serializer.toJson<String>(payloadHash),
      'status': serializer.toJson<String>(status),
      'retryCount': serializer.toJson<int>(retryCount),
      'lastError': serializer.toJson<String?>(lastError),
      'nextRetryAt': serializer.toJson<DateTime?>(nextRetryAt),
      'dealerId': serializer.toJson<String?>(dealerId),
      'deviceId': serializer.toJson<String?>(deviceId),
      'schemaVersion': serializer.toJson<int>(schemaVersion),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'syncedAt': serializer.toJson<DateTime?>(syncedAt),
      'remoteCommitId': serializer.toJson<String?>(remoteCommitId),
      'remoteAckJson': serializer.toJson<String?>(remoteAckJson),
    };
  }

  SyncOutboxData copyWith({
    String? id,
    String? operationId,
    String? aggregateType,
    String? aggregateId,
    String? eventType,
    String? payloadJson,
    String? payloadHash,
    String? status,
    int? retryCount,
    Value<String?> lastError = const Value.absent(),
    Value<DateTime?> nextRetryAt = const Value.absent(),
    Value<String?> dealerId = const Value.absent(),
    Value<String?> deviceId = const Value.absent(),
    int? schemaVersion,
    DateTime? createdAt,
    Value<DateTime?> syncedAt = const Value.absent(),
    Value<String?> remoteCommitId = const Value.absent(),
    Value<String?> remoteAckJson = const Value.absent(),
  }) => SyncOutboxData(
    id: id ?? this.id,
    operationId: operationId ?? this.operationId,
    aggregateType: aggregateType ?? this.aggregateType,
    aggregateId: aggregateId ?? this.aggregateId,
    eventType: eventType ?? this.eventType,
    payloadJson: payloadJson ?? this.payloadJson,
    payloadHash: payloadHash ?? this.payloadHash,
    status: status ?? this.status,
    retryCount: retryCount ?? this.retryCount,
    lastError: lastError.present ? lastError.value : this.lastError,
    nextRetryAt: nextRetryAt.present ? nextRetryAt.value : this.nextRetryAt,
    dealerId: dealerId.present ? dealerId.value : this.dealerId,
    deviceId: deviceId.present ? deviceId.value : this.deviceId,
    schemaVersion: schemaVersion ?? this.schemaVersion,
    createdAt: createdAt ?? this.createdAt,
    syncedAt: syncedAt.present ? syncedAt.value : this.syncedAt,
    remoteCommitId: remoteCommitId.present
        ? remoteCommitId.value
        : this.remoteCommitId,
    remoteAckJson: remoteAckJson.present
        ? remoteAckJson.value
        : this.remoteAckJson,
  );
  SyncOutboxData copyWithCompanion(SyncOutboxCompanion data) {
    return SyncOutboxData(
      id: data.id.present ? data.id.value : this.id,
      operationId: data.operationId.present
          ? data.operationId.value
          : this.operationId,
      aggregateType: data.aggregateType.present
          ? data.aggregateType.value
          : this.aggregateType,
      aggregateId: data.aggregateId.present
          ? data.aggregateId.value
          : this.aggregateId,
      eventType: data.eventType.present ? data.eventType.value : this.eventType,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      payloadHash: data.payloadHash.present
          ? data.payloadHash.value
          : this.payloadHash,
      status: data.status.present ? data.status.value : this.status,
      retryCount: data.retryCount.present
          ? data.retryCount.value
          : this.retryCount,
      lastError: data.lastError.present ? data.lastError.value : this.lastError,
      nextRetryAt: data.nextRetryAt.present
          ? data.nextRetryAt.value
          : this.nextRetryAt,
      dealerId: data.dealerId.present ? data.dealerId.value : this.dealerId,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      schemaVersion: data.schemaVersion.present
          ? data.schemaVersion.value
          : this.schemaVersion,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      syncedAt: data.syncedAt.present ? data.syncedAt.value : this.syncedAt,
      remoteCommitId: data.remoteCommitId.present
          ? data.remoteCommitId.value
          : this.remoteCommitId,
      remoteAckJson: data.remoteAckJson.present
          ? data.remoteAckJson.value
          : this.remoteAckJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncOutboxData(')
          ..write('id: $id, ')
          ..write('operationId: $operationId, ')
          ..write('aggregateType: $aggregateType, ')
          ..write('aggregateId: $aggregateId, ')
          ..write('eventType: $eventType, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('payloadHash: $payloadHash, ')
          ..write('status: $status, ')
          ..write('retryCount: $retryCount, ')
          ..write('lastError: $lastError, ')
          ..write('nextRetryAt: $nextRetryAt, ')
          ..write('dealerId: $dealerId, ')
          ..write('deviceId: $deviceId, ')
          ..write('schemaVersion: $schemaVersion, ')
          ..write('createdAt: $createdAt, ')
          ..write('syncedAt: $syncedAt, ')
          ..write('remoteCommitId: $remoteCommitId, ')
          ..write('remoteAckJson: $remoteAckJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    operationId,
    aggregateType,
    aggregateId,
    eventType,
    payloadJson,
    payloadHash,
    status,
    retryCount,
    lastError,
    nextRetryAt,
    dealerId,
    deviceId,
    schemaVersion,
    createdAt,
    syncedAt,
    remoteCommitId,
    remoteAckJson,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncOutboxData &&
          other.id == this.id &&
          other.operationId == this.operationId &&
          other.aggregateType == this.aggregateType &&
          other.aggregateId == this.aggregateId &&
          other.eventType == this.eventType &&
          other.payloadJson == this.payloadJson &&
          other.payloadHash == this.payloadHash &&
          other.status == this.status &&
          other.retryCount == this.retryCount &&
          other.lastError == this.lastError &&
          other.nextRetryAt == this.nextRetryAt &&
          other.dealerId == this.dealerId &&
          other.deviceId == this.deviceId &&
          other.schemaVersion == this.schemaVersion &&
          other.createdAt == this.createdAt &&
          other.syncedAt == this.syncedAt &&
          other.remoteCommitId == this.remoteCommitId &&
          other.remoteAckJson == this.remoteAckJson);
}

class SyncOutboxCompanion extends UpdateCompanion<SyncOutboxData> {
  final Value<String> id;
  final Value<String> operationId;
  final Value<String> aggregateType;
  final Value<String> aggregateId;
  final Value<String> eventType;
  final Value<String> payloadJson;
  final Value<String> payloadHash;
  final Value<String> status;
  final Value<int> retryCount;
  final Value<String?> lastError;
  final Value<DateTime?> nextRetryAt;
  final Value<String?> dealerId;
  final Value<String?> deviceId;
  final Value<int> schemaVersion;
  final Value<DateTime> createdAt;
  final Value<DateTime?> syncedAt;
  final Value<String?> remoteCommitId;
  final Value<String?> remoteAckJson;
  final Value<int> rowid;
  const SyncOutboxCompanion({
    this.id = const Value.absent(),
    this.operationId = const Value.absent(),
    this.aggregateType = const Value.absent(),
    this.aggregateId = const Value.absent(),
    this.eventType = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.payloadHash = const Value.absent(),
    this.status = const Value.absent(),
    this.retryCount = const Value.absent(),
    this.lastError = const Value.absent(),
    this.nextRetryAt = const Value.absent(),
    this.dealerId = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.schemaVersion = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.syncedAt = const Value.absent(),
    this.remoteCommitId = const Value.absent(),
    this.remoteAckJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncOutboxCompanion.insert({
    required String id,
    required String operationId,
    required String aggregateType,
    required String aggregateId,
    required String eventType,
    required String payloadJson,
    this.payloadHash = const Value.absent(),
    this.status = const Value.absent(),
    this.retryCount = const Value.absent(),
    this.lastError = const Value.absent(),
    this.nextRetryAt = const Value.absent(),
    this.dealerId = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.schemaVersion = const Value.absent(),
    required DateTime createdAt,
    this.syncedAt = const Value.absent(),
    this.remoteCommitId = const Value.absent(),
    this.remoteAckJson = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       operationId = Value(operationId),
       aggregateType = Value(aggregateType),
       aggregateId = Value(aggregateId),
       eventType = Value(eventType),
       payloadJson = Value(payloadJson),
       createdAt = Value(createdAt);
  static Insertable<SyncOutboxData> custom({
    Expression<String>? id,
    Expression<String>? operationId,
    Expression<String>? aggregateType,
    Expression<String>? aggregateId,
    Expression<String>? eventType,
    Expression<String>? payloadJson,
    Expression<String>? payloadHash,
    Expression<String>? status,
    Expression<int>? retryCount,
    Expression<String>? lastError,
    Expression<DateTime>? nextRetryAt,
    Expression<String>? dealerId,
    Expression<String>? deviceId,
    Expression<int>? schemaVersion,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? syncedAt,
    Expression<String>? remoteCommitId,
    Expression<String>? remoteAckJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (operationId != null) 'operation_id': operationId,
      if (aggregateType != null) 'aggregate_type': aggregateType,
      if (aggregateId != null) 'aggregate_id': aggregateId,
      if (eventType != null) 'event_type': eventType,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (payloadHash != null) 'payload_hash': payloadHash,
      if (status != null) 'status': status,
      if (retryCount != null) 'retry_count': retryCount,
      if (lastError != null) 'last_error': lastError,
      if (nextRetryAt != null) 'next_retry_at': nextRetryAt,
      if (dealerId != null) 'dealer_id': dealerId,
      if (deviceId != null) 'device_id': deviceId,
      if (schemaVersion != null) 'schema_version': schemaVersion,
      if (createdAt != null) 'created_at': createdAt,
      if (syncedAt != null) 'synced_at': syncedAt,
      if (remoteCommitId != null) 'remote_commit_id': remoteCommitId,
      if (remoteAckJson != null) 'remote_ack_json': remoteAckJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncOutboxCompanion copyWith({
    Value<String>? id,
    Value<String>? operationId,
    Value<String>? aggregateType,
    Value<String>? aggregateId,
    Value<String>? eventType,
    Value<String>? payloadJson,
    Value<String>? payloadHash,
    Value<String>? status,
    Value<int>? retryCount,
    Value<String?>? lastError,
    Value<DateTime?>? nextRetryAt,
    Value<String?>? dealerId,
    Value<String?>? deviceId,
    Value<int>? schemaVersion,
    Value<DateTime>? createdAt,
    Value<DateTime?>? syncedAt,
    Value<String?>? remoteCommitId,
    Value<String?>? remoteAckJson,
    Value<int>? rowid,
  }) {
    return SyncOutboxCompanion(
      id: id ?? this.id,
      operationId: operationId ?? this.operationId,
      aggregateType: aggregateType ?? this.aggregateType,
      aggregateId: aggregateId ?? this.aggregateId,
      eventType: eventType ?? this.eventType,
      payloadJson: payloadJson ?? this.payloadJson,
      payloadHash: payloadHash ?? this.payloadHash,
      status: status ?? this.status,
      retryCount: retryCount ?? this.retryCount,
      lastError: lastError ?? this.lastError,
      nextRetryAt: nextRetryAt ?? this.nextRetryAt,
      dealerId: dealerId ?? this.dealerId,
      deviceId: deviceId ?? this.deviceId,
      schemaVersion: schemaVersion ?? this.schemaVersion,
      createdAt: createdAt ?? this.createdAt,
      syncedAt: syncedAt ?? this.syncedAt,
      remoteCommitId: remoteCommitId ?? this.remoteCommitId,
      remoteAckJson: remoteAckJson ?? this.remoteAckJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (operationId.present) {
      map['operation_id'] = Variable<String>(operationId.value);
    }
    if (aggregateType.present) {
      map['aggregate_type'] = Variable<String>(aggregateType.value);
    }
    if (aggregateId.present) {
      map['aggregate_id'] = Variable<String>(aggregateId.value);
    }
    if (eventType.present) {
      map['event_type'] = Variable<String>(eventType.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (payloadHash.present) {
      map['payload_hash'] = Variable<String>(payloadHash.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (retryCount.present) {
      map['retry_count'] = Variable<int>(retryCount.value);
    }
    if (lastError.present) {
      map['last_error'] = Variable<String>(lastError.value);
    }
    if (nextRetryAt.present) {
      map['next_retry_at'] = Variable<DateTime>(nextRetryAt.value);
    }
    if (dealerId.present) {
      map['dealer_id'] = Variable<String>(dealerId.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (schemaVersion.present) {
      map['schema_version'] = Variable<int>(schemaVersion.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (syncedAt.present) {
      map['synced_at'] = Variable<DateTime>(syncedAt.value);
    }
    if (remoteCommitId.present) {
      map['remote_commit_id'] = Variable<String>(remoteCommitId.value);
    }
    if (remoteAckJson.present) {
      map['remote_ack_json'] = Variable<String>(remoteAckJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncOutboxCompanion(')
          ..write('id: $id, ')
          ..write('operationId: $operationId, ')
          ..write('aggregateType: $aggregateType, ')
          ..write('aggregateId: $aggregateId, ')
          ..write('eventType: $eventType, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('payloadHash: $payloadHash, ')
          ..write('status: $status, ')
          ..write('retryCount: $retryCount, ')
          ..write('lastError: $lastError, ')
          ..write('nextRetryAt: $nextRetryAt, ')
          ..write('dealerId: $dealerId, ')
          ..write('deviceId: $deviceId, ')
          ..write('schemaVersion: $schemaVersion, ')
          ..write('createdAt: $createdAt, ')
          ..write('syncedAt: $syncedAt, ')
          ..write('remoteCommitId: $remoteCommitId, ')
          ..write('remoteAckJson: $remoteAckJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncWatermarksTable extends SyncWatermarks
    with TableInfo<$SyncWatermarksTable, SyncWatermark> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncWatermarksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _streamNameMeta = const VerificationMeta(
    'streamName',
  );
  @override
  late final GeneratedColumn<String> streamName = GeneratedColumn<String>(
    'stream_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastAckOperationIdMeta =
      const VerificationMeta('lastAckOperationId');
  @override
  late final GeneratedColumn<String> lastAckOperationId =
      GeneratedColumn<String>(
        'last_ack_operation_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _lastCursorMeta = const VerificationMeta(
    'lastCursor',
  );
  @override
  late final GeneratedColumn<String> lastCursor = GeneratedColumn<String>(
    'last_cursor',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastSequenceMeta = const VerificationMeta(
    'lastSequence',
  );
  @override
  late final GeneratedColumn<int> lastSequence = GeneratedColumn<int>(
    'last_sequence',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    streamName,
    lastAckOperationId,
    lastCursor,
    lastSequence,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_watermarks';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncWatermark> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('stream_name')) {
      context.handle(
        _streamNameMeta,
        streamName.isAcceptableOrUnknown(data['stream_name']!, _streamNameMeta),
      );
    } else if (isInserting) {
      context.missing(_streamNameMeta);
    }
    if (data.containsKey('last_ack_operation_id')) {
      context.handle(
        _lastAckOperationIdMeta,
        lastAckOperationId.isAcceptableOrUnknown(
          data['last_ack_operation_id']!,
          _lastAckOperationIdMeta,
        ),
      );
    }
    if (data.containsKey('last_cursor')) {
      context.handle(
        _lastCursorMeta,
        lastCursor.isAcceptableOrUnknown(data['last_cursor']!, _lastCursorMeta),
      );
    }
    if (data.containsKey('last_sequence')) {
      context.handle(
        _lastSequenceMeta,
        lastSequence.isAcceptableOrUnknown(
          data['last_sequence']!,
          _lastSequenceMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {streamName};
  @override
  SyncWatermark map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncWatermark(
      streamName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}stream_name'],
      )!,
      lastAckOperationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_ack_operation_id'],
      ),
      lastCursor: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_cursor'],
      ),
      lastSequence: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_sequence'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $SyncWatermarksTable createAlias(String alias) {
    return $SyncWatermarksTable(attachedDatabase, alias);
  }
}

class SyncWatermark extends DataClass implements Insertable<SyncWatermark> {
  final String streamName;
  final String? lastAckOperationId;
  final String? lastCursor;
  final int lastSequence;
  final DateTime updatedAt;
  const SyncWatermark({
    required this.streamName,
    this.lastAckOperationId,
    this.lastCursor,
    required this.lastSequence,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['stream_name'] = Variable<String>(streamName);
    if (!nullToAbsent || lastAckOperationId != null) {
      map['last_ack_operation_id'] = Variable<String>(lastAckOperationId);
    }
    if (!nullToAbsent || lastCursor != null) {
      map['last_cursor'] = Variable<String>(lastCursor);
    }
    map['last_sequence'] = Variable<int>(lastSequence);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  SyncWatermarksCompanion toCompanion(bool nullToAbsent) {
    return SyncWatermarksCompanion(
      streamName: Value(streamName),
      lastAckOperationId: lastAckOperationId == null && nullToAbsent
          ? const Value.absent()
          : Value(lastAckOperationId),
      lastCursor: lastCursor == null && nullToAbsent
          ? const Value.absent()
          : Value(lastCursor),
      lastSequence: Value(lastSequence),
      updatedAt: Value(updatedAt),
    );
  }

  factory SyncWatermark.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncWatermark(
      streamName: serializer.fromJson<String>(json['streamName']),
      lastAckOperationId: serializer.fromJson<String?>(
        json['lastAckOperationId'],
      ),
      lastCursor: serializer.fromJson<String?>(json['lastCursor']),
      lastSequence: serializer.fromJson<int>(json['lastSequence']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'streamName': serializer.toJson<String>(streamName),
      'lastAckOperationId': serializer.toJson<String?>(lastAckOperationId),
      'lastCursor': serializer.toJson<String?>(lastCursor),
      'lastSequence': serializer.toJson<int>(lastSequence),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  SyncWatermark copyWith({
    String? streamName,
    Value<String?> lastAckOperationId = const Value.absent(),
    Value<String?> lastCursor = const Value.absent(),
    int? lastSequence,
    DateTime? updatedAt,
  }) => SyncWatermark(
    streamName: streamName ?? this.streamName,
    lastAckOperationId: lastAckOperationId.present
        ? lastAckOperationId.value
        : this.lastAckOperationId,
    lastCursor: lastCursor.present ? lastCursor.value : this.lastCursor,
    lastSequence: lastSequence ?? this.lastSequence,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  SyncWatermark copyWithCompanion(SyncWatermarksCompanion data) {
    return SyncWatermark(
      streamName: data.streamName.present
          ? data.streamName.value
          : this.streamName,
      lastAckOperationId: data.lastAckOperationId.present
          ? data.lastAckOperationId.value
          : this.lastAckOperationId,
      lastCursor: data.lastCursor.present
          ? data.lastCursor.value
          : this.lastCursor,
      lastSequence: data.lastSequence.present
          ? data.lastSequence.value
          : this.lastSequence,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncWatermark(')
          ..write('streamName: $streamName, ')
          ..write('lastAckOperationId: $lastAckOperationId, ')
          ..write('lastCursor: $lastCursor, ')
          ..write('lastSequence: $lastSequence, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    streamName,
    lastAckOperationId,
    lastCursor,
    lastSequence,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncWatermark &&
          other.streamName == this.streamName &&
          other.lastAckOperationId == this.lastAckOperationId &&
          other.lastCursor == this.lastCursor &&
          other.lastSequence == this.lastSequence &&
          other.updatedAt == this.updatedAt);
}

class SyncWatermarksCompanion extends UpdateCompanion<SyncWatermark> {
  final Value<String> streamName;
  final Value<String?> lastAckOperationId;
  final Value<String?> lastCursor;
  final Value<int> lastSequence;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const SyncWatermarksCompanion({
    this.streamName = const Value.absent(),
    this.lastAckOperationId = const Value.absent(),
    this.lastCursor = const Value.absent(),
    this.lastSequence = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncWatermarksCompanion.insert({
    required String streamName,
    this.lastAckOperationId = const Value.absent(),
    this.lastCursor = const Value.absent(),
    this.lastSequence = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : streamName = Value(streamName),
       updatedAt = Value(updatedAt);
  static Insertable<SyncWatermark> custom({
    Expression<String>? streamName,
    Expression<String>? lastAckOperationId,
    Expression<String>? lastCursor,
    Expression<int>? lastSequence,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (streamName != null) 'stream_name': streamName,
      if (lastAckOperationId != null)
        'last_ack_operation_id': lastAckOperationId,
      if (lastCursor != null) 'last_cursor': lastCursor,
      if (lastSequence != null) 'last_sequence': lastSequence,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncWatermarksCompanion copyWith({
    Value<String>? streamName,
    Value<String?>? lastAckOperationId,
    Value<String?>? lastCursor,
    Value<int>? lastSequence,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return SyncWatermarksCompanion(
      streamName: streamName ?? this.streamName,
      lastAckOperationId: lastAckOperationId ?? this.lastAckOperationId,
      lastCursor: lastCursor ?? this.lastCursor,
      lastSequence: lastSequence ?? this.lastSequence,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (streamName.present) {
      map['stream_name'] = Variable<String>(streamName.value);
    }
    if (lastAckOperationId.present) {
      map['last_ack_operation_id'] = Variable<String>(lastAckOperationId.value);
    }
    if (lastCursor.present) {
      map['last_cursor'] = Variable<String>(lastCursor.value);
    }
    if (lastSequence.present) {
      map['last_sequence'] = Variable<int>(lastSequence.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncWatermarksCompanion(')
          ..write('streamName: $streamName, ')
          ..write('lastAckOperationId: $lastAckOperationId, ')
          ..write('lastCursor: $lastCursor, ')
          ..write('lastSequence: $lastSequence, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $InboxDedupTable extends InboxDedup
    with TableInfo<$InboxDedupTable, InboxDedupData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $InboxDedupTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _operationIdMeta = const VerificationMeta(
    'operationId',
  );
  @override
  late final GeneratedColumn<String> operationId = GeneratedColumn<String>(
    'operation_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _processedAtMeta = const VerificationMeta(
    'processedAt',
  );
  @override
  late final GeneratedColumn<DateTime> processedAt = GeneratedColumn<DateTime>(
    'processed_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadHashMeta = const VerificationMeta(
    'payloadHash',
  );
  @override
  late final GeneratedColumn<String> payloadHash = GeneratedColumn<String>(
    'payload_hash',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [operationId, processedAt, payloadHash];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'inbox_dedup';
  @override
  VerificationContext validateIntegrity(
    Insertable<InboxDedupData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('operation_id')) {
      context.handle(
        _operationIdMeta,
        operationId.isAcceptableOrUnknown(
          data['operation_id']!,
          _operationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_operationIdMeta);
    }
    if (data.containsKey('processed_at')) {
      context.handle(
        _processedAtMeta,
        processedAt.isAcceptableOrUnknown(
          data['processed_at']!,
          _processedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_processedAtMeta);
    }
    if (data.containsKey('payload_hash')) {
      context.handle(
        _payloadHashMeta,
        payloadHash.isAcceptableOrUnknown(
          data['payload_hash']!,
          _payloadHashMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {operationId};
  @override
  InboxDedupData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return InboxDedupData(
      operationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}operation_id'],
      )!,
      processedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}processed_at'],
      )!,
      payloadHash: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_hash'],
      ),
    );
  }

  @override
  $InboxDedupTable createAlias(String alias) {
    return $InboxDedupTable(attachedDatabase, alias);
  }
}

class InboxDedupData extends DataClass implements Insertable<InboxDedupData> {
  final String operationId;
  final DateTime processedAt;
  final String? payloadHash;
  const InboxDedupData({
    required this.operationId,
    required this.processedAt,
    this.payloadHash,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['operation_id'] = Variable<String>(operationId);
    map['processed_at'] = Variable<DateTime>(processedAt);
    if (!nullToAbsent || payloadHash != null) {
      map['payload_hash'] = Variable<String>(payloadHash);
    }
    return map;
  }

  InboxDedupCompanion toCompanion(bool nullToAbsent) {
    return InboxDedupCompanion(
      operationId: Value(operationId),
      processedAt: Value(processedAt),
      payloadHash: payloadHash == null && nullToAbsent
          ? const Value.absent()
          : Value(payloadHash),
    );
  }

  factory InboxDedupData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return InboxDedupData(
      operationId: serializer.fromJson<String>(json['operationId']),
      processedAt: serializer.fromJson<DateTime>(json['processedAt']),
      payloadHash: serializer.fromJson<String?>(json['payloadHash']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'operationId': serializer.toJson<String>(operationId),
      'processedAt': serializer.toJson<DateTime>(processedAt),
      'payloadHash': serializer.toJson<String?>(payloadHash),
    };
  }

  InboxDedupData copyWith({
    String? operationId,
    DateTime? processedAt,
    Value<String?> payloadHash = const Value.absent(),
  }) => InboxDedupData(
    operationId: operationId ?? this.operationId,
    processedAt: processedAt ?? this.processedAt,
    payloadHash: payloadHash.present ? payloadHash.value : this.payloadHash,
  );
  InboxDedupData copyWithCompanion(InboxDedupCompanion data) {
    return InboxDedupData(
      operationId: data.operationId.present
          ? data.operationId.value
          : this.operationId,
      processedAt: data.processedAt.present
          ? data.processedAt.value
          : this.processedAt,
      payloadHash: data.payloadHash.present
          ? data.payloadHash.value
          : this.payloadHash,
    );
  }

  @override
  String toString() {
    return (StringBuffer('InboxDedupData(')
          ..write('operationId: $operationId, ')
          ..write('processedAt: $processedAt, ')
          ..write('payloadHash: $payloadHash')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(operationId, processedAt, payloadHash);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is InboxDedupData &&
          other.operationId == this.operationId &&
          other.processedAt == this.processedAt &&
          other.payloadHash == this.payloadHash);
}

class InboxDedupCompanion extends UpdateCompanion<InboxDedupData> {
  final Value<String> operationId;
  final Value<DateTime> processedAt;
  final Value<String?> payloadHash;
  final Value<int> rowid;
  const InboxDedupCompanion({
    this.operationId = const Value.absent(),
    this.processedAt = const Value.absent(),
    this.payloadHash = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  InboxDedupCompanion.insert({
    required String operationId,
    required DateTime processedAt,
    this.payloadHash = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : operationId = Value(operationId),
       processedAt = Value(processedAt);
  static Insertable<InboxDedupData> custom({
    Expression<String>? operationId,
    Expression<DateTime>? processedAt,
    Expression<String>? payloadHash,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (operationId != null) 'operation_id': operationId,
      if (processedAt != null) 'processed_at': processedAt,
      if (payloadHash != null) 'payload_hash': payloadHash,
      if (rowid != null) 'rowid': rowid,
    });
  }

  InboxDedupCompanion copyWith({
    Value<String>? operationId,
    Value<DateTime>? processedAt,
    Value<String?>? payloadHash,
    Value<int>? rowid,
  }) {
    return InboxDedupCompanion(
      operationId: operationId ?? this.operationId,
      processedAt: processedAt ?? this.processedAt,
      payloadHash: payloadHash ?? this.payloadHash,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (operationId.present) {
      map['operation_id'] = Variable<String>(operationId.value);
    }
    if (processedAt.present) {
      map['processed_at'] = Variable<DateTime>(processedAt.value);
    }
    if (payloadHash.present) {
      map['payload_hash'] = Variable<String>(payloadHash.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('InboxDedupCompanion(')
          ..write('operationId: $operationId, ')
          ..write('processedAt: $processedAt, ')
          ..write('payloadHash: $payloadHash, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncConflictsTable extends SyncConflicts
    with TableInfo<$SyncConflictsTable, SyncConflict> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncConflictsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _operationIdMeta = const VerificationMeta(
    'operationId',
  );
  @override
  late final GeneratedColumn<String> operationId = GeneratedColumn<String>(
    'operation_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _conflictTypeMeta = const VerificationMeta(
    'conflictType',
  );
  @override
  late final GeneratedColumn<String> conflictType = GeneratedColumn<String>(
    'conflict_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _detailsJsonMeta = const VerificationMeta(
    'detailsJson',
  );
  @override
  late final GeneratedColumn<String> detailsJson = GeneratedColumn<String>(
    'details_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('open'),
  );
  static const VerificationMeta _resolvedAtMeta = const VerificationMeta(
    'resolvedAt',
  );
  @override
  late final GeneratedColumn<DateTime> resolvedAt = GeneratedColumn<DateTime>(
    'resolved_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    operationId,
    conflictType,
    detailsJson,
    status,
    resolvedAt,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_conflicts';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncConflict> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('operation_id')) {
      context.handle(
        _operationIdMeta,
        operationId.isAcceptableOrUnknown(
          data['operation_id']!,
          _operationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_operationIdMeta);
    }
    if (data.containsKey('conflict_type')) {
      context.handle(
        _conflictTypeMeta,
        conflictType.isAcceptableOrUnknown(
          data['conflict_type']!,
          _conflictTypeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_conflictTypeMeta);
    }
    if (data.containsKey('details_json')) {
      context.handle(
        _detailsJsonMeta,
        detailsJson.isAcceptableOrUnknown(
          data['details_json']!,
          _detailsJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_detailsJsonMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('resolved_at')) {
      context.handle(
        _resolvedAtMeta,
        resolvedAt.isAcceptableOrUnknown(data['resolved_at']!, _resolvedAtMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SyncConflict map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncConflict(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      operationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}operation_id'],
      )!,
      conflictType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}conflict_type'],
      )!,
      detailsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}details_json'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      resolvedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}resolved_at'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $SyncConflictsTable createAlias(String alias) {
    return $SyncConflictsTable(attachedDatabase, alias);
  }
}

class SyncConflict extends DataClass implements Insertable<SyncConflict> {
  final String id;
  final String operationId;
  final String conflictType;
  final String detailsJson;
  final String status;
  final DateTime? resolvedAt;
  final DateTime createdAt;
  const SyncConflict({
    required this.id,
    required this.operationId,
    required this.conflictType,
    required this.detailsJson,
    required this.status,
    this.resolvedAt,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['operation_id'] = Variable<String>(operationId);
    map['conflict_type'] = Variable<String>(conflictType);
    map['details_json'] = Variable<String>(detailsJson);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || resolvedAt != null) {
      map['resolved_at'] = Variable<DateTime>(resolvedAt);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  SyncConflictsCompanion toCompanion(bool nullToAbsent) {
    return SyncConflictsCompanion(
      id: Value(id),
      operationId: Value(operationId),
      conflictType: Value(conflictType),
      detailsJson: Value(detailsJson),
      status: Value(status),
      resolvedAt: resolvedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(resolvedAt),
      createdAt: Value(createdAt),
    );
  }

  factory SyncConflict.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncConflict(
      id: serializer.fromJson<String>(json['id']),
      operationId: serializer.fromJson<String>(json['operationId']),
      conflictType: serializer.fromJson<String>(json['conflictType']),
      detailsJson: serializer.fromJson<String>(json['detailsJson']),
      status: serializer.fromJson<String>(json['status']),
      resolvedAt: serializer.fromJson<DateTime?>(json['resolvedAt']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'operationId': serializer.toJson<String>(operationId),
      'conflictType': serializer.toJson<String>(conflictType),
      'detailsJson': serializer.toJson<String>(detailsJson),
      'status': serializer.toJson<String>(status),
      'resolvedAt': serializer.toJson<DateTime?>(resolvedAt),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  SyncConflict copyWith({
    String? id,
    String? operationId,
    String? conflictType,
    String? detailsJson,
    String? status,
    Value<DateTime?> resolvedAt = const Value.absent(),
    DateTime? createdAt,
  }) => SyncConflict(
    id: id ?? this.id,
    operationId: operationId ?? this.operationId,
    conflictType: conflictType ?? this.conflictType,
    detailsJson: detailsJson ?? this.detailsJson,
    status: status ?? this.status,
    resolvedAt: resolvedAt.present ? resolvedAt.value : this.resolvedAt,
    createdAt: createdAt ?? this.createdAt,
  );
  SyncConflict copyWithCompanion(SyncConflictsCompanion data) {
    return SyncConflict(
      id: data.id.present ? data.id.value : this.id,
      operationId: data.operationId.present
          ? data.operationId.value
          : this.operationId,
      conflictType: data.conflictType.present
          ? data.conflictType.value
          : this.conflictType,
      detailsJson: data.detailsJson.present
          ? data.detailsJson.value
          : this.detailsJson,
      status: data.status.present ? data.status.value : this.status,
      resolvedAt: data.resolvedAt.present
          ? data.resolvedAt.value
          : this.resolvedAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncConflict(')
          ..write('id: $id, ')
          ..write('operationId: $operationId, ')
          ..write('conflictType: $conflictType, ')
          ..write('detailsJson: $detailsJson, ')
          ..write('status: $status, ')
          ..write('resolvedAt: $resolvedAt, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    operationId,
    conflictType,
    detailsJson,
    status,
    resolvedAt,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncConflict &&
          other.id == this.id &&
          other.operationId == this.operationId &&
          other.conflictType == this.conflictType &&
          other.detailsJson == this.detailsJson &&
          other.status == this.status &&
          other.resolvedAt == this.resolvedAt &&
          other.createdAt == this.createdAt);
}

class SyncConflictsCompanion extends UpdateCompanion<SyncConflict> {
  final Value<String> id;
  final Value<String> operationId;
  final Value<String> conflictType;
  final Value<String> detailsJson;
  final Value<String> status;
  final Value<DateTime?> resolvedAt;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const SyncConflictsCompanion({
    this.id = const Value.absent(),
    this.operationId = const Value.absent(),
    this.conflictType = const Value.absent(),
    this.detailsJson = const Value.absent(),
    this.status = const Value.absent(),
    this.resolvedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncConflictsCompanion.insert({
    required String id,
    required String operationId,
    required String conflictType,
    required String detailsJson,
    this.status = const Value.absent(),
    this.resolvedAt = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       operationId = Value(operationId),
       conflictType = Value(conflictType),
       detailsJson = Value(detailsJson),
       createdAt = Value(createdAt);
  static Insertable<SyncConflict> custom({
    Expression<String>? id,
    Expression<String>? operationId,
    Expression<String>? conflictType,
    Expression<String>? detailsJson,
    Expression<String>? status,
    Expression<DateTime>? resolvedAt,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (operationId != null) 'operation_id': operationId,
      if (conflictType != null) 'conflict_type': conflictType,
      if (detailsJson != null) 'details_json': detailsJson,
      if (status != null) 'status': status,
      if (resolvedAt != null) 'resolved_at': resolvedAt,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncConflictsCompanion copyWith({
    Value<String>? id,
    Value<String>? operationId,
    Value<String>? conflictType,
    Value<String>? detailsJson,
    Value<String>? status,
    Value<DateTime?>? resolvedAt,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return SyncConflictsCompanion(
      id: id ?? this.id,
      operationId: operationId ?? this.operationId,
      conflictType: conflictType ?? this.conflictType,
      detailsJson: detailsJson ?? this.detailsJson,
      status: status ?? this.status,
      resolvedAt: resolvedAt ?? this.resolvedAt,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (operationId.present) {
      map['operation_id'] = Variable<String>(operationId.value);
    }
    if (conflictType.present) {
      map['conflict_type'] = Variable<String>(conflictType.value);
    }
    if (detailsJson.present) {
      map['details_json'] = Variable<String>(detailsJson.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (resolvedAt.present) {
      map['resolved_at'] = Variable<DateTime>(resolvedAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncConflictsCompanion(')
          ..write('id: $id, ')
          ..write('operationId: $operationId, ')
          ..write('conflictType: $conflictType, ')
          ..write('detailsJson: $detailsJson, ')
          ..write('status: $status, ')
          ..write('resolvedAt: $resolvedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncDependencyQueueTable extends SyncDependencyQueue
    with TableInfo<$SyncDependencyQueueTable, SyncDependencyQueueData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncDependencyQueueTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _operationIdMeta = const VerificationMeta(
    'operationId',
  );
  @override
  late final GeneratedColumn<String> operationId = GeneratedColumn<String>(
    'operation_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _missingAggregateTypeMeta =
      const VerificationMeta('missingAggregateType');
  @override
  late final GeneratedColumn<String> missingAggregateType =
      GeneratedColumn<String>(
        'missing_aggregate_type',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _missingAggregateIdMeta =
      const VerificationMeta('missingAggregateId');
  @override
  late final GeneratedColumn<String> missingAggregateId =
      GeneratedColumn<String>(
        'missing_aggregate_id',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _eventJsonMeta = const VerificationMeta(
    'eventJson',
  );
  @override
  late final GeneratedColumn<String> eventJson = GeneratedColumn<String>(
    'event_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _retryAttemptsMeta = const VerificationMeta(
    'retryAttempts',
  );
  @override
  late final GeneratedColumn<int> retryAttempts = GeneratedColumn<int>(
    'retry_attempts',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    operationId,
    missingAggregateType,
    missingAggregateId,
    eventJson,
    retryAttempts,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_dependency_queue';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncDependencyQueueData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('operation_id')) {
      context.handle(
        _operationIdMeta,
        operationId.isAcceptableOrUnknown(
          data['operation_id']!,
          _operationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_operationIdMeta);
    }
    if (data.containsKey('missing_aggregate_type')) {
      context.handle(
        _missingAggregateTypeMeta,
        missingAggregateType.isAcceptableOrUnknown(
          data['missing_aggregate_type']!,
          _missingAggregateTypeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_missingAggregateTypeMeta);
    }
    if (data.containsKey('missing_aggregate_id')) {
      context.handle(
        _missingAggregateIdMeta,
        missingAggregateId.isAcceptableOrUnknown(
          data['missing_aggregate_id']!,
          _missingAggregateIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_missingAggregateIdMeta);
    }
    if (data.containsKey('event_json')) {
      context.handle(
        _eventJsonMeta,
        eventJson.isAcceptableOrUnknown(data['event_json']!, _eventJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_eventJsonMeta);
    }
    if (data.containsKey('retry_attempts')) {
      context.handle(
        _retryAttemptsMeta,
        retryAttempts.isAcceptableOrUnknown(
          data['retry_attempts']!,
          _retryAttemptsMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SyncDependencyQueueData map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncDependencyQueueData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      operationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}operation_id'],
      )!,
      missingAggregateType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}missing_aggregate_type'],
      )!,
      missingAggregateId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}missing_aggregate_id'],
      )!,
      eventJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}event_json'],
      )!,
      retryAttempts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}retry_attempts'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $SyncDependencyQueueTable createAlias(String alias) {
    return $SyncDependencyQueueTable(attachedDatabase, alias);
  }
}

class SyncDependencyQueueData extends DataClass
    implements Insertable<SyncDependencyQueueData> {
  final String id;
  final String operationId;
  final String missingAggregateType;
  final String missingAggregateId;
  final String eventJson;
  final int retryAttempts;
  final DateTime createdAt;
  const SyncDependencyQueueData({
    required this.id,
    required this.operationId,
    required this.missingAggregateType,
    required this.missingAggregateId,
    required this.eventJson,
    required this.retryAttempts,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['operation_id'] = Variable<String>(operationId);
    map['missing_aggregate_type'] = Variable<String>(missingAggregateType);
    map['missing_aggregate_id'] = Variable<String>(missingAggregateId);
    map['event_json'] = Variable<String>(eventJson);
    map['retry_attempts'] = Variable<int>(retryAttempts);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  SyncDependencyQueueCompanion toCompanion(bool nullToAbsent) {
    return SyncDependencyQueueCompanion(
      id: Value(id),
      operationId: Value(operationId),
      missingAggregateType: Value(missingAggregateType),
      missingAggregateId: Value(missingAggregateId),
      eventJson: Value(eventJson),
      retryAttempts: Value(retryAttempts),
      createdAt: Value(createdAt),
    );
  }

  factory SyncDependencyQueueData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncDependencyQueueData(
      id: serializer.fromJson<String>(json['id']),
      operationId: serializer.fromJson<String>(json['operationId']),
      missingAggregateType: serializer.fromJson<String>(
        json['missingAggregateType'],
      ),
      missingAggregateId: serializer.fromJson<String>(
        json['missingAggregateId'],
      ),
      eventJson: serializer.fromJson<String>(json['eventJson']),
      retryAttempts: serializer.fromJson<int>(json['retryAttempts']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'operationId': serializer.toJson<String>(operationId),
      'missingAggregateType': serializer.toJson<String>(missingAggregateType),
      'missingAggregateId': serializer.toJson<String>(missingAggregateId),
      'eventJson': serializer.toJson<String>(eventJson),
      'retryAttempts': serializer.toJson<int>(retryAttempts),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  SyncDependencyQueueData copyWith({
    String? id,
    String? operationId,
    String? missingAggregateType,
    String? missingAggregateId,
    String? eventJson,
    int? retryAttempts,
    DateTime? createdAt,
  }) => SyncDependencyQueueData(
    id: id ?? this.id,
    operationId: operationId ?? this.operationId,
    missingAggregateType: missingAggregateType ?? this.missingAggregateType,
    missingAggregateId: missingAggregateId ?? this.missingAggregateId,
    eventJson: eventJson ?? this.eventJson,
    retryAttempts: retryAttempts ?? this.retryAttempts,
    createdAt: createdAt ?? this.createdAt,
  );
  SyncDependencyQueueData copyWithCompanion(SyncDependencyQueueCompanion data) {
    return SyncDependencyQueueData(
      id: data.id.present ? data.id.value : this.id,
      operationId: data.operationId.present
          ? data.operationId.value
          : this.operationId,
      missingAggregateType: data.missingAggregateType.present
          ? data.missingAggregateType.value
          : this.missingAggregateType,
      missingAggregateId: data.missingAggregateId.present
          ? data.missingAggregateId.value
          : this.missingAggregateId,
      eventJson: data.eventJson.present ? data.eventJson.value : this.eventJson,
      retryAttempts: data.retryAttempts.present
          ? data.retryAttempts.value
          : this.retryAttempts,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncDependencyQueueData(')
          ..write('id: $id, ')
          ..write('operationId: $operationId, ')
          ..write('missingAggregateType: $missingAggregateType, ')
          ..write('missingAggregateId: $missingAggregateId, ')
          ..write('eventJson: $eventJson, ')
          ..write('retryAttempts: $retryAttempts, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    operationId,
    missingAggregateType,
    missingAggregateId,
    eventJson,
    retryAttempts,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncDependencyQueueData &&
          other.id == this.id &&
          other.operationId == this.operationId &&
          other.missingAggregateType == this.missingAggregateType &&
          other.missingAggregateId == this.missingAggregateId &&
          other.eventJson == this.eventJson &&
          other.retryAttempts == this.retryAttempts &&
          other.createdAt == this.createdAt);
}

class SyncDependencyQueueCompanion
    extends UpdateCompanion<SyncDependencyQueueData> {
  final Value<String> id;
  final Value<String> operationId;
  final Value<String> missingAggregateType;
  final Value<String> missingAggregateId;
  final Value<String> eventJson;
  final Value<int> retryAttempts;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const SyncDependencyQueueCompanion({
    this.id = const Value.absent(),
    this.operationId = const Value.absent(),
    this.missingAggregateType = const Value.absent(),
    this.missingAggregateId = const Value.absent(),
    this.eventJson = const Value.absent(),
    this.retryAttempts = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncDependencyQueueCompanion.insert({
    required String id,
    required String operationId,
    required String missingAggregateType,
    required String missingAggregateId,
    required String eventJson,
    this.retryAttempts = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       operationId = Value(operationId),
       missingAggregateType = Value(missingAggregateType),
       missingAggregateId = Value(missingAggregateId),
       eventJson = Value(eventJson),
       createdAt = Value(createdAt);
  static Insertable<SyncDependencyQueueData> custom({
    Expression<String>? id,
    Expression<String>? operationId,
    Expression<String>? missingAggregateType,
    Expression<String>? missingAggregateId,
    Expression<String>? eventJson,
    Expression<int>? retryAttempts,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (operationId != null) 'operation_id': operationId,
      if (missingAggregateType != null)
        'missing_aggregate_type': missingAggregateType,
      if (missingAggregateId != null)
        'missing_aggregate_id': missingAggregateId,
      if (eventJson != null) 'event_json': eventJson,
      if (retryAttempts != null) 'retry_attempts': retryAttempts,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncDependencyQueueCompanion copyWith({
    Value<String>? id,
    Value<String>? operationId,
    Value<String>? missingAggregateType,
    Value<String>? missingAggregateId,
    Value<String>? eventJson,
    Value<int>? retryAttempts,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return SyncDependencyQueueCompanion(
      id: id ?? this.id,
      operationId: operationId ?? this.operationId,
      missingAggregateType: missingAggregateType ?? this.missingAggregateType,
      missingAggregateId: missingAggregateId ?? this.missingAggregateId,
      eventJson: eventJson ?? this.eventJson,
      retryAttempts: retryAttempts ?? this.retryAttempts,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (operationId.present) {
      map['operation_id'] = Variable<String>(operationId.value);
    }
    if (missingAggregateType.present) {
      map['missing_aggregate_type'] = Variable<String>(
        missingAggregateType.value,
      );
    }
    if (missingAggregateId.present) {
      map['missing_aggregate_id'] = Variable<String>(missingAggregateId.value);
    }
    if (eventJson.present) {
      map['event_json'] = Variable<String>(eventJson.value);
    }
    if (retryAttempts.present) {
      map['retry_attempts'] = Variable<int>(retryAttempts.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncDependencyQueueCompanion(')
          ..write('id: $id, ')
          ..write('operationId: $operationId, ')
          ..write('missingAggregateType: $missingAggregateType, ')
          ..write('missingAggregateId: $missingAggregateId, ')
          ..write('eventJson: $eventJson, ')
          ..write('retryAttempts: $retryAttempts, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AuditLogsTable extends AuditLogs
    with TableInfo<$AuditLogsTable, AuditLog> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AuditLogsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _operationIdMeta = const VerificationMeta(
    'operationId',
  );
  @override
  late final GeneratedColumn<String> operationId = GeneratedColumn<String>(
    'operation_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _actorUidMeta = const VerificationMeta(
    'actorUid',
  );
  @override
  late final GeneratedColumn<String> actorUid = GeneratedColumn<String>(
    'actor_uid',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _actionMeta = const VerificationMeta('action');
  @override
  late final GeneratedColumn<String> action = GeneratedColumn<String>(
    'action',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entityTypeMeta = const VerificationMeta(
    'entityType',
  );
  @override
  late final GeneratedColumn<String> entityType = GeneratedColumn<String>(
    'entity_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entityIdMeta = const VerificationMeta(
    'entityId',
  );
  @override
  late final GeneratedColumn<String> entityId = GeneratedColumn<String>(
    'entity_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _reasonMeta = const VerificationMeta('reason');
  @override
  late final GeneratedColumn<String> reason = GeneratedColumn<String>(
    'reason',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _metadataJsonMeta = const VerificationMeta(
    'metadataJson',
  );
  @override
  late final GeneratedColumn<String> metadataJson = GeneratedColumn<String>(
    'metadata_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    operationId,
    actorUid,
    deviceId,
    action,
    entityType,
    entityId,
    reason,
    metadataJson,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'audit_logs';
  @override
  VerificationContext validateIntegrity(
    Insertable<AuditLog> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('operation_id')) {
      context.handle(
        _operationIdMeta,
        operationId.isAcceptableOrUnknown(
          data['operation_id']!,
          _operationIdMeta,
        ),
      );
    }
    if (data.containsKey('actor_uid')) {
      context.handle(
        _actorUidMeta,
        actorUid.isAcceptableOrUnknown(data['actor_uid']!, _actorUidMeta),
      );
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    }
    if (data.containsKey('action')) {
      context.handle(
        _actionMeta,
        action.isAcceptableOrUnknown(data['action']!, _actionMeta),
      );
    } else if (isInserting) {
      context.missing(_actionMeta);
    }
    if (data.containsKey('entity_type')) {
      context.handle(
        _entityTypeMeta,
        entityType.isAcceptableOrUnknown(data['entity_type']!, _entityTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_entityTypeMeta);
    }
    if (data.containsKey('entity_id')) {
      context.handle(
        _entityIdMeta,
        entityId.isAcceptableOrUnknown(data['entity_id']!, _entityIdMeta),
      );
    } else if (isInserting) {
      context.missing(_entityIdMeta);
    }
    if (data.containsKey('reason')) {
      context.handle(
        _reasonMeta,
        reason.isAcceptableOrUnknown(data['reason']!, _reasonMeta),
      );
    }
    if (data.containsKey('metadata_json')) {
      context.handle(
        _metadataJsonMeta,
        metadataJson.isAcceptableOrUnknown(
          data['metadata_json']!,
          _metadataJsonMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AuditLog map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AuditLog(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      operationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}operation_id'],
      ),
      actorUid: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}actor_uid'],
      ),
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      ),
      action: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}action'],
      )!,
      entityType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_type'],
      )!,
      entityId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_id'],
      )!,
      reason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reason'],
      ),
      metadataJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}metadata_json'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $AuditLogsTable createAlias(String alias) {
    return $AuditLogsTable(attachedDatabase, alias);
  }
}

class AuditLog extends DataClass implements Insertable<AuditLog> {
  final String id;
  final String? operationId;
  final String? actorUid;
  final String? deviceId;
  final String action;
  final String entityType;
  final String entityId;
  final String? reason;
  final String? metadataJson;
  final DateTime createdAt;
  const AuditLog({
    required this.id,
    this.operationId,
    this.actorUid,
    this.deviceId,
    required this.action,
    required this.entityType,
    required this.entityId,
    this.reason,
    this.metadataJson,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || operationId != null) {
      map['operation_id'] = Variable<String>(operationId);
    }
    if (!nullToAbsent || actorUid != null) {
      map['actor_uid'] = Variable<String>(actorUid);
    }
    if (!nullToAbsent || deviceId != null) {
      map['device_id'] = Variable<String>(deviceId);
    }
    map['action'] = Variable<String>(action);
    map['entity_type'] = Variable<String>(entityType);
    map['entity_id'] = Variable<String>(entityId);
    if (!nullToAbsent || reason != null) {
      map['reason'] = Variable<String>(reason);
    }
    if (!nullToAbsent || metadataJson != null) {
      map['metadata_json'] = Variable<String>(metadataJson);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  AuditLogsCompanion toCompanion(bool nullToAbsent) {
    return AuditLogsCompanion(
      id: Value(id),
      operationId: operationId == null && nullToAbsent
          ? const Value.absent()
          : Value(operationId),
      actorUid: actorUid == null && nullToAbsent
          ? const Value.absent()
          : Value(actorUid),
      deviceId: deviceId == null && nullToAbsent
          ? const Value.absent()
          : Value(deviceId),
      action: Value(action),
      entityType: Value(entityType),
      entityId: Value(entityId),
      reason: reason == null && nullToAbsent
          ? const Value.absent()
          : Value(reason),
      metadataJson: metadataJson == null && nullToAbsent
          ? const Value.absent()
          : Value(metadataJson),
      createdAt: Value(createdAt),
    );
  }

  factory AuditLog.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AuditLog(
      id: serializer.fromJson<String>(json['id']),
      operationId: serializer.fromJson<String?>(json['operationId']),
      actorUid: serializer.fromJson<String?>(json['actorUid']),
      deviceId: serializer.fromJson<String?>(json['deviceId']),
      action: serializer.fromJson<String>(json['action']),
      entityType: serializer.fromJson<String>(json['entityType']),
      entityId: serializer.fromJson<String>(json['entityId']),
      reason: serializer.fromJson<String?>(json['reason']),
      metadataJson: serializer.fromJson<String?>(json['metadataJson']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'operationId': serializer.toJson<String?>(operationId),
      'actorUid': serializer.toJson<String?>(actorUid),
      'deviceId': serializer.toJson<String?>(deviceId),
      'action': serializer.toJson<String>(action),
      'entityType': serializer.toJson<String>(entityType),
      'entityId': serializer.toJson<String>(entityId),
      'reason': serializer.toJson<String?>(reason),
      'metadataJson': serializer.toJson<String?>(metadataJson),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  AuditLog copyWith({
    String? id,
    Value<String?> operationId = const Value.absent(),
    Value<String?> actorUid = const Value.absent(),
    Value<String?> deviceId = const Value.absent(),
    String? action,
    String? entityType,
    String? entityId,
    Value<String?> reason = const Value.absent(),
    Value<String?> metadataJson = const Value.absent(),
    DateTime? createdAt,
  }) => AuditLog(
    id: id ?? this.id,
    operationId: operationId.present ? operationId.value : this.operationId,
    actorUid: actorUid.present ? actorUid.value : this.actorUid,
    deviceId: deviceId.present ? deviceId.value : this.deviceId,
    action: action ?? this.action,
    entityType: entityType ?? this.entityType,
    entityId: entityId ?? this.entityId,
    reason: reason.present ? reason.value : this.reason,
    metadataJson: metadataJson.present ? metadataJson.value : this.metadataJson,
    createdAt: createdAt ?? this.createdAt,
  );
  AuditLog copyWithCompanion(AuditLogsCompanion data) {
    return AuditLog(
      id: data.id.present ? data.id.value : this.id,
      operationId: data.operationId.present
          ? data.operationId.value
          : this.operationId,
      actorUid: data.actorUid.present ? data.actorUid.value : this.actorUid,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      action: data.action.present ? data.action.value : this.action,
      entityType: data.entityType.present
          ? data.entityType.value
          : this.entityType,
      entityId: data.entityId.present ? data.entityId.value : this.entityId,
      reason: data.reason.present ? data.reason.value : this.reason,
      metadataJson: data.metadataJson.present
          ? data.metadataJson.value
          : this.metadataJson,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AuditLog(')
          ..write('id: $id, ')
          ..write('operationId: $operationId, ')
          ..write('actorUid: $actorUid, ')
          ..write('deviceId: $deviceId, ')
          ..write('action: $action, ')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId, ')
          ..write('reason: $reason, ')
          ..write('metadataJson: $metadataJson, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    operationId,
    actorUid,
    deviceId,
    action,
    entityType,
    entityId,
    reason,
    metadataJson,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AuditLog &&
          other.id == this.id &&
          other.operationId == this.operationId &&
          other.actorUid == this.actorUid &&
          other.deviceId == this.deviceId &&
          other.action == this.action &&
          other.entityType == this.entityType &&
          other.entityId == this.entityId &&
          other.reason == this.reason &&
          other.metadataJson == this.metadataJson &&
          other.createdAt == this.createdAt);
}

class AuditLogsCompanion extends UpdateCompanion<AuditLog> {
  final Value<String> id;
  final Value<String?> operationId;
  final Value<String?> actorUid;
  final Value<String?> deviceId;
  final Value<String> action;
  final Value<String> entityType;
  final Value<String> entityId;
  final Value<String?> reason;
  final Value<String?> metadataJson;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const AuditLogsCompanion({
    this.id = const Value.absent(),
    this.operationId = const Value.absent(),
    this.actorUid = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.action = const Value.absent(),
    this.entityType = const Value.absent(),
    this.entityId = const Value.absent(),
    this.reason = const Value.absent(),
    this.metadataJson = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AuditLogsCompanion.insert({
    required String id,
    this.operationId = const Value.absent(),
    this.actorUid = const Value.absent(),
    this.deviceId = const Value.absent(),
    required String action,
    required String entityType,
    required String entityId,
    this.reason = const Value.absent(),
    this.metadataJson = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       action = Value(action),
       entityType = Value(entityType),
       entityId = Value(entityId),
       createdAt = Value(createdAt);
  static Insertable<AuditLog> custom({
    Expression<String>? id,
    Expression<String>? operationId,
    Expression<String>? actorUid,
    Expression<String>? deviceId,
    Expression<String>? action,
    Expression<String>? entityType,
    Expression<String>? entityId,
    Expression<String>? reason,
    Expression<String>? metadataJson,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (operationId != null) 'operation_id': operationId,
      if (actorUid != null) 'actor_uid': actorUid,
      if (deviceId != null) 'device_id': deviceId,
      if (action != null) 'action': action,
      if (entityType != null) 'entity_type': entityType,
      if (entityId != null) 'entity_id': entityId,
      if (reason != null) 'reason': reason,
      if (metadataJson != null) 'metadata_json': metadataJson,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AuditLogsCompanion copyWith({
    Value<String>? id,
    Value<String?>? operationId,
    Value<String?>? actorUid,
    Value<String?>? deviceId,
    Value<String>? action,
    Value<String>? entityType,
    Value<String>? entityId,
    Value<String?>? reason,
    Value<String?>? metadataJson,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return AuditLogsCompanion(
      id: id ?? this.id,
      operationId: operationId ?? this.operationId,
      actorUid: actorUid ?? this.actorUid,
      deviceId: deviceId ?? this.deviceId,
      action: action ?? this.action,
      entityType: entityType ?? this.entityType,
      entityId: entityId ?? this.entityId,
      reason: reason ?? this.reason,
      metadataJson: metadataJson ?? this.metadataJson,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (operationId.present) {
      map['operation_id'] = Variable<String>(operationId.value);
    }
    if (actorUid.present) {
      map['actor_uid'] = Variable<String>(actorUid.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (action.present) {
      map['action'] = Variable<String>(action.value);
    }
    if (entityType.present) {
      map['entity_type'] = Variable<String>(entityType.value);
    }
    if (entityId.present) {
      map['entity_id'] = Variable<String>(entityId.value);
    }
    if (reason.present) {
      map['reason'] = Variable<String>(reason.value);
    }
    if (metadataJson.present) {
      map['metadata_json'] = Variable<String>(metadataJson.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AuditLogsCompanion(')
          ..write('id: $id, ')
          ..write('operationId: $operationId, ')
          ..write('actorUid: $actorUid, ')
          ..write('deviceId: $deviceId, ')
          ..write('action: $action, ')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId, ')
          ..write('reason: $reason, ')
          ..write('metadataJson: $metadataJson, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TransactionCorrectionsTable extends TransactionCorrections
    with TableInfo<$TransactionCorrectionsTable, TransactionCorrection> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TransactionCorrectionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dealerIdMeta = const VerificationMeta(
    'dealerId',
  );
  @override
  late final GeneratedColumn<String> dealerId = GeneratedColumn<String>(
    'dealer_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _transactionTypeMeta = const VerificationMeta(
    'transactionType',
  );
  @override
  late final GeneratedColumn<String> transactionType = GeneratedColumn<String>(
    'transaction_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _originalTransactionIdMeta =
      const VerificationMeta('originalTransactionId');
  @override
  late final GeneratedColumn<String> originalTransactionId =
      GeneratedColumn<String>(
        'original_transaction_id',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _originalOperationIdMeta =
      const VerificationMeta('originalOperationId');
  @override
  late final GeneratedColumn<String> originalOperationId =
      GeneratedColumn<String>(
        'original_operation_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _originalJournalEntryIdMeta =
      const VerificationMeta('originalJournalEntryId');
  @override
  late final GeneratedColumn<String> originalJournalEntryId =
      GeneratedColumn<String>(
        'original_journal_entry_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _reversalJournalEntryIdMeta =
      const VerificationMeta('reversalJournalEntryId');
  @override
  late final GeneratedColumn<String> reversalJournalEntryId =
      GeneratedColumn<String>(
        'reversal_journal_entry_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _reversalOperationIdMeta =
      const VerificationMeta('reversalOperationId');
  @override
  late final GeneratedColumn<String> reversalOperationId =
      GeneratedColumn<String>(
        'reversal_operation_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _replacementTransactionIdMeta =
      const VerificationMeta('replacementTransactionId');
  @override
  late final GeneratedColumn<String> replacementTransactionId =
      GeneratedColumn<String>(
        'replacement_transaction_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _replacementOperationIdMeta =
      const VerificationMeta('replacementOperationId');
  @override
  late final GeneratedColumn<String> replacementOperationId =
      GeneratedColumn<String>(
        'replacement_operation_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _replacementJournalEntryIdMeta =
      const VerificationMeta('replacementJournalEntryId');
  @override
  late final GeneratedColumn<String> replacementJournalEntryId =
      GeneratedColumn<String>(
        'replacement_journal_entry_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _relatedDealIdMeta = const VerificationMeta(
    'relatedDealId',
  );
  @override
  late final GeneratedColumn<String> relatedDealId = GeneratedColumn<String>(
    'related_deal_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _replacementDealIdMeta = const VerificationMeta(
    'replacementDealId',
  );
  @override
  late final GeneratedColumn<String> replacementDealId =
      GeneratedColumn<String>(
        'replacement_deal_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _reasonMeta = const VerificationMeta('reason');
  @override
  late final GeneratedColumn<String> reason = GeneratedColumn<String>(
    'reason',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _postingDateMeta = const VerificationMeta(
    'postingDate',
  );
  @override
  late final GeneratedColumn<String> postingDate = GeneratedColumn<String>(
    'posting_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('completed'),
  );
  static const VerificationMeta _previousCorrectionIdMeta =
      const VerificationMeta('previousCorrectionId');
  @override
  late final GeneratedColumn<String> previousCorrectionId =
      GeneratedColumn<String>(
        'previous_correction_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _replacementSummaryJsonMeta =
      const VerificationMeta('replacementSummaryJson');
  @override
  late final GeneratedColumn<String> replacementSummaryJson =
      GeneratedColumn<String>(
        'replacement_summary_json',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    dealerId,
    transactionType,
    originalTransactionId,
    originalOperationId,
    originalJournalEntryId,
    reversalJournalEntryId,
    reversalOperationId,
    replacementTransactionId,
    replacementOperationId,
    replacementJournalEntryId,
    relatedDealId,
    replacementDealId,
    reason,
    postingDate,
    status,
    previousCorrectionId,
    replacementSummaryJson,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'transaction_corrections';
  @override
  VerificationContext validateIntegrity(
    Insertable<TransactionCorrection> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('dealer_id')) {
      context.handle(
        _dealerIdMeta,
        dealerId.isAcceptableOrUnknown(data['dealer_id']!, _dealerIdMeta),
      );
    }
    if (data.containsKey('transaction_type')) {
      context.handle(
        _transactionTypeMeta,
        transactionType.isAcceptableOrUnknown(
          data['transaction_type']!,
          _transactionTypeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_transactionTypeMeta);
    }
    if (data.containsKey('original_transaction_id')) {
      context.handle(
        _originalTransactionIdMeta,
        originalTransactionId.isAcceptableOrUnknown(
          data['original_transaction_id']!,
          _originalTransactionIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_originalTransactionIdMeta);
    }
    if (data.containsKey('original_operation_id')) {
      context.handle(
        _originalOperationIdMeta,
        originalOperationId.isAcceptableOrUnknown(
          data['original_operation_id']!,
          _originalOperationIdMeta,
        ),
      );
    }
    if (data.containsKey('original_journal_entry_id')) {
      context.handle(
        _originalJournalEntryIdMeta,
        originalJournalEntryId.isAcceptableOrUnknown(
          data['original_journal_entry_id']!,
          _originalJournalEntryIdMeta,
        ),
      );
    }
    if (data.containsKey('reversal_journal_entry_id')) {
      context.handle(
        _reversalJournalEntryIdMeta,
        reversalJournalEntryId.isAcceptableOrUnknown(
          data['reversal_journal_entry_id']!,
          _reversalJournalEntryIdMeta,
        ),
      );
    }
    if (data.containsKey('reversal_operation_id')) {
      context.handle(
        _reversalOperationIdMeta,
        reversalOperationId.isAcceptableOrUnknown(
          data['reversal_operation_id']!,
          _reversalOperationIdMeta,
        ),
      );
    }
    if (data.containsKey('replacement_transaction_id')) {
      context.handle(
        _replacementTransactionIdMeta,
        replacementTransactionId.isAcceptableOrUnknown(
          data['replacement_transaction_id']!,
          _replacementTransactionIdMeta,
        ),
      );
    }
    if (data.containsKey('replacement_operation_id')) {
      context.handle(
        _replacementOperationIdMeta,
        replacementOperationId.isAcceptableOrUnknown(
          data['replacement_operation_id']!,
          _replacementOperationIdMeta,
        ),
      );
    }
    if (data.containsKey('replacement_journal_entry_id')) {
      context.handle(
        _replacementJournalEntryIdMeta,
        replacementJournalEntryId.isAcceptableOrUnknown(
          data['replacement_journal_entry_id']!,
          _replacementJournalEntryIdMeta,
        ),
      );
    }
    if (data.containsKey('related_deal_id')) {
      context.handle(
        _relatedDealIdMeta,
        relatedDealId.isAcceptableOrUnknown(
          data['related_deal_id']!,
          _relatedDealIdMeta,
        ),
      );
    }
    if (data.containsKey('replacement_deal_id')) {
      context.handle(
        _replacementDealIdMeta,
        replacementDealId.isAcceptableOrUnknown(
          data['replacement_deal_id']!,
          _replacementDealIdMeta,
        ),
      );
    }
    if (data.containsKey('reason')) {
      context.handle(
        _reasonMeta,
        reason.isAcceptableOrUnknown(data['reason']!, _reasonMeta),
      );
    } else if (isInserting) {
      context.missing(_reasonMeta);
    }
    if (data.containsKey('posting_date')) {
      context.handle(
        _postingDateMeta,
        postingDate.isAcceptableOrUnknown(
          data['posting_date']!,
          _postingDateMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_postingDateMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('previous_correction_id')) {
      context.handle(
        _previousCorrectionIdMeta,
        previousCorrectionId.isAcceptableOrUnknown(
          data['previous_correction_id']!,
          _previousCorrectionIdMeta,
        ),
      );
    }
    if (data.containsKey('replacement_summary_json')) {
      context.handle(
        _replacementSummaryJsonMeta,
        replacementSummaryJson.isAcceptableOrUnknown(
          data['replacement_summary_json']!,
          _replacementSummaryJsonMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TransactionCorrection map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TransactionCorrection(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      dealerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dealer_id'],
      ),
      transactionType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}transaction_type'],
      )!,
      originalTransactionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}original_transaction_id'],
      )!,
      originalOperationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}original_operation_id'],
      ),
      originalJournalEntryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}original_journal_entry_id'],
      ),
      reversalJournalEntryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reversal_journal_entry_id'],
      ),
      reversalOperationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reversal_operation_id'],
      ),
      replacementTransactionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}replacement_transaction_id'],
      ),
      replacementOperationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}replacement_operation_id'],
      ),
      replacementJournalEntryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}replacement_journal_entry_id'],
      ),
      relatedDealId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}related_deal_id'],
      ),
      replacementDealId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}replacement_deal_id'],
      ),
      reason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reason'],
      )!,
      postingDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}posting_date'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      previousCorrectionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}previous_correction_id'],
      ),
      replacementSummaryJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}replacement_summary_json'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $TransactionCorrectionsTable createAlias(String alias) {
    return $TransactionCorrectionsTable(attachedDatabase, alias);
  }
}

class TransactionCorrection extends DataClass
    implements Insertable<TransactionCorrection> {
  final String id;
  final String? dealerId;
  final String transactionType;
  final String originalTransactionId;
  final String? originalOperationId;
  final String? originalJournalEntryId;
  final String? reversalJournalEntryId;
  final String? reversalOperationId;
  final String? replacementTransactionId;
  final String? replacementOperationId;
  final String? replacementJournalEntryId;
  final String? relatedDealId;
  final String? replacementDealId;
  final String reason;
  final String postingDate;
  final String status;
  final String? previousCorrectionId;
  final String? replacementSummaryJson;
  final DateTime createdAt;
  const TransactionCorrection({
    required this.id,
    this.dealerId,
    required this.transactionType,
    required this.originalTransactionId,
    this.originalOperationId,
    this.originalJournalEntryId,
    this.reversalJournalEntryId,
    this.reversalOperationId,
    this.replacementTransactionId,
    this.replacementOperationId,
    this.replacementJournalEntryId,
    this.relatedDealId,
    this.replacementDealId,
    required this.reason,
    required this.postingDate,
    required this.status,
    this.previousCorrectionId,
    this.replacementSummaryJson,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || dealerId != null) {
      map['dealer_id'] = Variable<String>(dealerId);
    }
    map['transaction_type'] = Variable<String>(transactionType);
    map['original_transaction_id'] = Variable<String>(originalTransactionId);
    if (!nullToAbsent || originalOperationId != null) {
      map['original_operation_id'] = Variable<String>(originalOperationId);
    }
    if (!nullToAbsent || originalJournalEntryId != null) {
      map['original_journal_entry_id'] = Variable<String>(
        originalJournalEntryId,
      );
    }
    if (!nullToAbsent || reversalJournalEntryId != null) {
      map['reversal_journal_entry_id'] = Variable<String>(
        reversalJournalEntryId,
      );
    }
    if (!nullToAbsent || reversalOperationId != null) {
      map['reversal_operation_id'] = Variable<String>(reversalOperationId);
    }
    if (!nullToAbsent || replacementTransactionId != null) {
      map['replacement_transaction_id'] = Variable<String>(
        replacementTransactionId,
      );
    }
    if (!nullToAbsent || replacementOperationId != null) {
      map['replacement_operation_id'] = Variable<String>(
        replacementOperationId,
      );
    }
    if (!nullToAbsent || replacementJournalEntryId != null) {
      map['replacement_journal_entry_id'] = Variable<String>(
        replacementJournalEntryId,
      );
    }
    if (!nullToAbsent || relatedDealId != null) {
      map['related_deal_id'] = Variable<String>(relatedDealId);
    }
    if (!nullToAbsent || replacementDealId != null) {
      map['replacement_deal_id'] = Variable<String>(replacementDealId);
    }
    map['reason'] = Variable<String>(reason);
    map['posting_date'] = Variable<String>(postingDate);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || previousCorrectionId != null) {
      map['previous_correction_id'] = Variable<String>(previousCorrectionId);
    }
    if (!nullToAbsent || replacementSummaryJson != null) {
      map['replacement_summary_json'] = Variable<String>(
        replacementSummaryJson,
      );
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  TransactionCorrectionsCompanion toCompanion(bool nullToAbsent) {
    return TransactionCorrectionsCompanion(
      id: Value(id),
      dealerId: dealerId == null && nullToAbsent
          ? const Value.absent()
          : Value(dealerId),
      transactionType: Value(transactionType),
      originalTransactionId: Value(originalTransactionId),
      originalOperationId: originalOperationId == null && nullToAbsent
          ? const Value.absent()
          : Value(originalOperationId),
      originalJournalEntryId: originalJournalEntryId == null && nullToAbsent
          ? const Value.absent()
          : Value(originalJournalEntryId),
      reversalJournalEntryId: reversalJournalEntryId == null && nullToAbsent
          ? const Value.absent()
          : Value(reversalJournalEntryId),
      reversalOperationId: reversalOperationId == null && nullToAbsent
          ? const Value.absent()
          : Value(reversalOperationId),
      replacementTransactionId: replacementTransactionId == null && nullToAbsent
          ? const Value.absent()
          : Value(replacementTransactionId),
      replacementOperationId: replacementOperationId == null && nullToAbsent
          ? const Value.absent()
          : Value(replacementOperationId),
      replacementJournalEntryId:
          replacementJournalEntryId == null && nullToAbsent
          ? const Value.absent()
          : Value(replacementJournalEntryId),
      relatedDealId: relatedDealId == null && nullToAbsent
          ? const Value.absent()
          : Value(relatedDealId),
      replacementDealId: replacementDealId == null && nullToAbsent
          ? const Value.absent()
          : Value(replacementDealId),
      reason: Value(reason),
      postingDate: Value(postingDate),
      status: Value(status),
      previousCorrectionId: previousCorrectionId == null && nullToAbsent
          ? const Value.absent()
          : Value(previousCorrectionId),
      replacementSummaryJson: replacementSummaryJson == null && nullToAbsent
          ? const Value.absent()
          : Value(replacementSummaryJson),
      createdAt: Value(createdAt),
    );
  }

  factory TransactionCorrection.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TransactionCorrection(
      id: serializer.fromJson<String>(json['id']),
      dealerId: serializer.fromJson<String?>(json['dealerId']),
      transactionType: serializer.fromJson<String>(json['transactionType']),
      originalTransactionId: serializer.fromJson<String>(
        json['originalTransactionId'],
      ),
      originalOperationId: serializer.fromJson<String?>(
        json['originalOperationId'],
      ),
      originalJournalEntryId: serializer.fromJson<String?>(
        json['originalJournalEntryId'],
      ),
      reversalJournalEntryId: serializer.fromJson<String?>(
        json['reversalJournalEntryId'],
      ),
      reversalOperationId: serializer.fromJson<String?>(
        json['reversalOperationId'],
      ),
      replacementTransactionId: serializer.fromJson<String?>(
        json['replacementTransactionId'],
      ),
      replacementOperationId: serializer.fromJson<String?>(
        json['replacementOperationId'],
      ),
      replacementJournalEntryId: serializer.fromJson<String?>(
        json['replacementJournalEntryId'],
      ),
      relatedDealId: serializer.fromJson<String?>(json['relatedDealId']),
      replacementDealId: serializer.fromJson<String?>(
        json['replacementDealId'],
      ),
      reason: serializer.fromJson<String>(json['reason']),
      postingDate: serializer.fromJson<String>(json['postingDate']),
      status: serializer.fromJson<String>(json['status']),
      previousCorrectionId: serializer.fromJson<String?>(
        json['previousCorrectionId'],
      ),
      replacementSummaryJson: serializer.fromJson<String?>(
        json['replacementSummaryJson'],
      ),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'dealerId': serializer.toJson<String?>(dealerId),
      'transactionType': serializer.toJson<String>(transactionType),
      'originalTransactionId': serializer.toJson<String>(originalTransactionId),
      'originalOperationId': serializer.toJson<String?>(originalOperationId),
      'originalJournalEntryId': serializer.toJson<String?>(
        originalJournalEntryId,
      ),
      'reversalJournalEntryId': serializer.toJson<String?>(
        reversalJournalEntryId,
      ),
      'reversalOperationId': serializer.toJson<String?>(reversalOperationId),
      'replacementTransactionId': serializer.toJson<String?>(
        replacementTransactionId,
      ),
      'replacementOperationId': serializer.toJson<String?>(
        replacementOperationId,
      ),
      'replacementJournalEntryId': serializer.toJson<String?>(
        replacementJournalEntryId,
      ),
      'relatedDealId': serializer.toJson<String?>(relatedDealId),
      'replacementDealId': serializer.toJson<String?>(replacementDealId),
      'reason': serializer.toJson<String>(reason),
      'postingDate': serializer.toJson<String>(postingDate),
      'status': serializer.toJson<String>(status),
      'previousCorrectionId': serializer.toJson<String?>(previousCorrectionId),
      'replacementSummaryJson': serializer.toJson<String?>(
        replacementSummaryJson,
      ),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  TransactionCorrection copyWith({
    String? id,
    Value<String?> dealerId = const Value.absent(),
    String? transactionType,
    String? originalTransactionId,
    Value<String?> originalOperationId = const Value.absent(),
    Value<String?> originalJournalEntryId = const Value.absent(),
    Value<String?> reversalJournalEntryId = const Value.absent(),
    Value<String?> reversalOperationId = const Value.absent(),
    Value<String?> replacementTransactionId = const Value.absent(),
    Value<String?> replacementOperationId = const Value.absent(),
    Value<String?> replacementJournalEntryId = const Value.absent(),
    Value<String?> relatedDealId = const Value.absent(),
    Value<String?> replacementDealId = const Value.absent(),
    String? reason,
    String? postingDate,
    String? status,
    Value<String?> previousCorrectionId = const Value.absent(),
    Value<String?> replacementSummaryJson = const Value.absent(),
    DateTime? createdAt,
  }) => TransactionCorrection(
    id: id ?? this.id,
    dealerId: dealerId.present ? dealerId.value : this.dealerId,
    transactionType: transactionType ?? this.transactionType,
    originalTransactionId: originalTransactionId ?? this.originalTransactionId,
    originalOperationId: originalOperationId.present
        ? originalOperationId.value
        : this.originalOperationId,
    originalJournalEntryId: originalJournalEntryId.present
        ? originalJournalEntryId.value
        : this.originalJournalEntryId,
    reversalJournalEntryId: reversalJournalEntryId.present
        ? reversalJournalEntryId.value
        : this.reversalJournalEntryId,
    reversalOperationId: reversalOperationId.present
        ? reversalOperationId.value
        : this.reversalOperationId,
    replacementTransactionId: replacementTransactionId.present
        ? replacementTransactionId.value
        : this.replacementTransactionId,
    replacementOperationId: replacementOperationId.present
        ? replacementOperationId.value
        : this.replacementOperationId,
    replacementJournalEntryId: replacementJournalEntryId.present
        ? replacementJournalEntryId.value
        : this.replacementJournalEntryId,
    relatedDealId: relatedDealId.present
        ? relatedDealId.value
        : this.relatedDealId,
    replacementDealId: replacementDealId.present
        ? replacementDealId.value
        : this.replacementDealId,
    reason: reason ?? this.reason,
    postingDate: postingDate ?? this.postingDate,
    status: status ?? this.status,
    previousCorrectionId: previousCorrectionId.present
        ? previousCorrectionId.value
        : this.previousCorrectionId,
    replacementSummaryJson: replacementSummaryJson.present
        ? replacementSummaryJson.value
        : this.replacementSummaryJson,
    createdAt: createdAt ?? this.createdAt,
  );
  TransactionCorrection copyWithCompanion(
    TransactionCorrectionsCompanion data,
  ) {
    return TransactionCorrection(
      id: data.id.present ? data.id.value : this.id,
      dealerId: data.dealerId.present ? data.dealerId.value : this.dealerId,
      transactionType: data.transactionType.present
          ? data.transactionType.value
          : this.transactionType,
      originalTransactionId: data.originalTransactionId.present
          ? data.originalTransactionId.value
          : this.originalTransactionId,
      originalOperationId: data.originalOperationId.present
          ? data.originalOperationId.value
          : this.originalOperationId,
      originalJournalEntryId: data.originalJournalEntryId.present
          ? data.originalJournalEntryId.value
          : this.originalJournalEntryId,
      reversalJournalEntryId: data.reversalJournalEntryId.present
          ? data.reversalJournalEntryId.value
          : this.reversalJournalEntryId,
      reversalOperationId: data.reversalOperationId.present
          ? data.reversalOperationId.value
          : this.reversalOperationId,
      replacementTransactionId: data.replacementTransactionId.present
          ? data.replacementTransactionId.value
          : this.replacementTransactionId,
      replacementOperationId: data.replacementOperationId.present
          ? data.replacementOperationId.value
          : this.replacementOperationId,
      replacementJournalEntryId: data.replacementJournalEntryId.present
          ? data.replacementJournalEntryId.value
          : this.replacementJournalEntryId,
      relatedDealId: data.relatedDealId.present
          ? data.relatedDealId.value
          : this.relatedDealId,
      replacementDealId: data.replacementDealId.present
          ? data.replacementDealId.value
          : this.replacementDealId,
      reason: data.reason.present ? data.reason.value : this.reason,
      postingDate: data.postingDate.present
          ? data.postingDate.value
          : this.postingDate,
      status: data.status.present ? data.status.value : this.status,
      previousCorrectionId: data.previousCorrectionId.present
          ? data.previousCorrectionId.value
          : this.previousCorrectionId,
      replacementSummaryJson: data.replacementSummaryJson.present
          ? data.replacementSummaryJson.value
          : this.replacementSummaryJson,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TransactionCorrection(')
          ..write('id: $id, ')
          ..write('dealerId: $dealerId, ')
          ..write('transactionType: $transactionType, ')
          ..write('originalTransactionId: $originalTransactionId, ')
          ..write('originalOperationId: $originalOperationId, ')
          ..write('originalJournalEntryId: $originalJournalEntryId, ')
          ..write('reversalJournalEntryId: $reversalJournalEntryId, ')
          ..write('reversalOperationId: $reversalOperationId, ')
          ..write('replacementTransactionId: $replacementTransactionId, ')
          ..write('replacementOperationId: $replacementOperationId, ')
          ..write('replacementJournalEntryId: $replacementJournalEntryId, ')
          ..write('relatedDealId: $relatedDealId, ')
          ..write('replacementDealId: $replacementDealId, ')
          ..write('reason: $reason, ')
          ..write('postingDate: $postingDate, ')
          ..write('status: $status, ')
          ..write('previousCorrectionId: $previousCorrectionId, ')
          ..write('replacementSummaryJson: $replacementSummaryJson, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    dealerId,
    transactionType,
    originalTransactionId,
    originalOperationId,
    originalJournalEntryId,
    reversalJournalEntryId,
    reversalOperationId,
    replacementTransactionId,
    replacementOperationId,
    replacementJournalEntryId,
    relatedDealId,
    replacementDealId,
    reason,
    postingDate,
    status,
    previousCorrectionId,
    replacementSummaryJson,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TransactionCorrection &&
          other.id == this.id &&
          other.dealerId == this.dealerId &&
          other.transactionType == this.transactionType &&
          other.originalTransactionId == this.originalTransactionId &&
          other.originalOperationId == this.originalOperationId &&
          other.originalJournalEntryId == this.originalJournalEntryId &&
          other.reversalJournalEntryId == this.reversalJournalEntryId &&
          other.reversalOperationId == this.reversalOperationId &&
          other.replacementTransactionId == this.replacementTransactionId &&
          other.replacementOperationId == this.replacementOperationId &&
          other.replacementJournalEntryId == this.replacementJournalEntryId &&
          other.relatedDealId == this.relatedDealId &&
          other.replacementDealId == this.replacementDealId &&
          other.reason == this.reason &&
          other.postingDate == this.postingDate &&
          other.status == this.status &&
          other.previousCorrectionId == this.previousCorrectionId &&
          other.replacementSummaryJson == this.replacementSummaryJson &&
          other.createdAt == this.createdAt);
}

class TransactionCorrectionsCompanion
    extends UpdateCompanion<TransactionCorrection> {
  final Value<String> id;
  final Value<String?> dealerId;
  final Value<String> transactionType;
  final Value<String> originalTransactionId;
  final Value<String?> originalOperationId;
  final Value<String?> originalJournalEntryId;
  final Value<String?> reversalJournalEntryId;
  final Value<String?> reversalOperationId;
  final Value<String?> replacementTransactionId;
  final Value<String?> replacementOperationId;
  final Value<String?> replacementJournalEntryId;
  final Value<String?> relatedDealId;
  final Value<String?> replacementDealId;
  final Value<String> reason;
  final Value<String> postingDate;
  final Value<String> status;
  final Value<String?> previousCorrectionId;
  final Value<String?> replacementSummaryJson;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const TransactionCorrectionsCompanion({
    this.id = const Value.absent(),
    this.dealerId = const Value.absent(),
    this.transactionType = const Value.absent(),
    this.originalTransactionId = const Value.absent(),
    this.originalOperationId = const Value.absent(),
    this.originalJournalEntryId = const Value.absent(),
    this.reversalJournalEntryId = const Value.absent(),
    this.reversalOperationId = const Value.absent(),
    this.replacementTransactionId = const Value.absent(),
    this.replacementOperationId = const Value.absent(),
    this.replacementJournalEntryId = const Value.absent(),
    this.relatedDealId = const Value.absent(),
    this.replacementDealId = const Value.absent(),
    this.reason = const Value.absent(),
    this.postingDate = const Value.absent(),
    this.status = const Value.absent(),
    this.previousCorrectionId = const Value.absent(),
    this.replacementSummaryJson = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TransactionCorrectionsCompanion.insert({
    required String id,
    this.dealerId = const Value.absent(),
    required String transactionType,
    required String originalTransactionId,
    this.originalOperationId = const Value.absent(),
    this.originalJournalEntryId = const Value.absent(),
    this.reversalJournalEntryId = const Value.absent(),
    this.reversalOperationId = const Value.absent(),
    this.replacementTransactionId = const Value.absent(),
    this.replacementOperationId = const Value.absent(),
    this.replacementJournalEntryId = const Value.absent(),
    this.relatedDealId = const Value.absent(),
    this.replacementDealId = const Value.absent(),
    required String reason,
    required String postingDate,
    this.status = const Value.absent(),
    this.previousCorrectionId = const Value.absent(),
    this.replacementSummaryJson = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       transactionType = Value(transactionType),
       originalTransactionId = Value(originalTransactionId),
       reason = Value(reason),
       postingDate = Value(postingDate),
       createdAt = Value(createdAt);
  static Insertable<TransactionCorrection> custom({
    Expression<String>? id,
    Expression<String>? dealerId,
    Expression<String>? transactionType,
    Expression<String>? originalTransactionId,
    Expression<String>? originalOperationId,
    Expression<String>? originalJournalEntryId,
    Expression<String>? reversalJournalEntryId,
    Expression<String>? reversalOperationId,
    Expression<String>? replacementTransactionId,
    Expression<String>? replacementOperationId,
    Expression<String>? replacementJournalEntryId,
    Expression<String>? relatedDealId,
    Expression<String>? replacementDealId,
    Expression<String>? reason,
    Expression<String>? postingDate,
    Expression<String>? status,
    Expression<String>? previousCorrectionId,
    Expression<String>? replacementSummaryJson,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (dealerId != null) 'dealer_id': dealerId,
      if (transactionType != null) 'transaction_type': transactionType,
      if (originalTransactionId != null)
        'original_transaction_id': originalTransactionId,
      if (originalOperationId != null)
        'original_operation_id': originalOperationId,
      if (originalJournalEntryId != null)
        'original_journal_entry_id': originalJournalEntryId,
      if (reversalJournalEntryId != null)
        'reversal_journal_entry_id': reversalJournalEntryId,
      if (reversalOperationId != null)
        'reversal_operation_id': reversalOperationId,
      if (replacementTransactionId != null)
        'replacement_transaction_id': replacementTransactionId,
      if (replacementOperationId != null)
        'replacement_operation_id': replacementOperationId,
      if (replacementJournalEntryId != null)
        'replacement_journal_entry_id': replacementJournalEntryId,
      if (relatedDealId != null) 'related_deal_id': relatedDealId,
      if (replacementDealId != null) 'replacement_deal_id': replacementDealId,
      if (reason != null) 'reason': reason,
      if (postingDate != null) 'posting_date': postingDate,
      if (status != null) 'status': status,
      if (previousCorrectionId != null)
        'previous_correction_id': previousCorrectionId,
      if (replacementSummaryJson != null)
        'replacement_summary_json': replacementSummaryJson,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TransactionCorrectionsCompanion copyWith({
    Value<String>? id,
    Value<String?>? dealerId,
    Value<String>? transactionType,
    Value<String>? originalTransactionId,
    Value<String?>? originalOperationId,
    Value<String?>? originalJournalEntryId,
    Value<String?>? reversalJournalEntryId,
    Value<String?>? reversalOperationId,
    Value<String?>? replacementTransactionId,
    Value<String?>? replacementOperationId,
    Value<String?>? replacementJournalEntryId,
    Value<String?>? relatedDealId,
    Value<String?>? replacementDealId,
    Value<String>? reason,
    Value<String>? postingDate,
    Value<String>? status,
    Value<String?>? previousCorrectionId,
    Value<String?>? replacementSummaryJson,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return TransactionCorrectionsCompanion(
      id: id ?? this.id,
      dealerId: dealerId ?? this.dealerId,
      transactionType: transactionType ?? this.transactionType,
      originalTransactionId:
          originalTransactionId ?? this.originalTransactionId,
      originalOperationId: originalOperationId ?? this.originalOperationId,
      originalJournalEntryId:
          originalJournalEntryId ?? this.originalJournalEntryId,
      reversalJournalEntryId:
          reversalJournalEntryId ?? this.reversalJournalEntryId,
      reversalOperationId: reversalOperationId ?? this.reversalOperationId,
      replacementTransactionId:
          replacementTransactionId ?? this.replacementTransactionId,
      replacementOperationId:
          replacementOperationId ?? this.replacementOperationId,
      replacementJournalEntryId:
          replacementJournalEntryId ?? this.replacementJournalEntryId,
      relatedDealId: relatedDealId ?? this.relatedDealId,
      replacementDealId: replacementDealId ?? this.replacementDealId,
      reason: reason ?? this.reason,
      postingDate: postingDate ?? this.postingDate,
      status: status ?? this.status,
      previousCorrectionId: previousCorrectionId ?? this.previousCorrectionId,
      replacementSummaryJson:
          replacementSummaryJson ?? this.replacementSummaryJson,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (dealerId.present) {
      map['dealer_id'] = Variable<String>(dealerId.value);
    }
    if (transactionType.present) {
      map['transaction_type'] = Variable<String>(transactionType.value);
    }
    if (originalTransactionId.present) {
      map['original_transaction_id'] = Variable<String>(
        originalTransactionId.value,
      );
    }
    if (originalOperationId.present) {
      map['original_operation_id'] = Variable<String>(
        originalOperationId.value,
      );
    }
    if (originalJournalEntryId.present) {
      map['original_journal_entry_id'] = Variable<String>(
        originalJournalEntryId.value,
      );
    }
    if (reversalJournalEntryId.present) {
      map['reversal_journal_entry_id'] = Variable<String>(
        reversalJournalEntryId.value,
      );
    }
    if (reversalOperationId.present) {
      map['reversal_operation_id'] = Variable<String>(
        reversalOperationId.value,
      );
    }
    if (replacementTransactionId.present) {
      map['replacement_transaction_id'] = Variable<String>(
        replacementTransactionId.value,
      );
    }
    if (replacementOperationId.present) {
      map['replacement_operation_id'] = Variable<String>(
        replacementOperationId.value,
      );
    }
    if (replacementJournalEntryId.present) {
      map['replacement_journal_entry_id'] = Variable<String>(
        replacementJournalEntryId.value,
      );
    }
    if (relatedDealId.present) {
      map['related_deal_id'] = Variable<String>(relatedDealId.value);
    }
    if (replacementDealId.present) {
      map['replacement_deal_id'] = Variable<String>(replacementDealId.value);
    }
    if (reason.present) {
      map['reason'] = Variable<String>(reason.value);
    }
    if (postingDate.present) {
      map['posting_date'] = Variable<String>(postingDate.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (previousCorrectionId.present) {
      map['previous_correction_id'] = Variable<String>(
        previousCorrectionId.value,
      );
    }
    if (replacementSummaryJson.present) {
      map['replacement_summary_json'] = Variable<String>(
        replacementSummaryJson.value,
      );
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TransactionCorrectionsCompanion(')
          ..write('id: $id, ')
          ..write('dealerId: $dealerId, ')
          ..write('transactionType: $transactionType, ')
          ..write('originalTransactionId: $originalTransactionId, ')
          ..write('originalOperationId: $originalOperationId, ')
          ..write('originalJournalEntryId: $originalJournalEntryId, ')
          ..write('reversalJournalEntryId: $reversalJournalEntryId, ')
          ..write('reversalOperationId: $reversalOperationId, ')
          ..write('replacementTransactionId: $replacementTransactionId, ')
          ..write('replacementOperationId: $replacementOperationId, ')
          ..write('replacementJournalEntryId: $replacementJournalEntryId, ')
          ..write('relatedDealId: $relatedDealId, ')
          ..write('replacementDealId: $replacementDealId, ')
          ..write('reason: $reason, ')
          ..write('postingDate: $postingDate, ')
          ..write('status: $status, ')
          ..write('previousCorrectionId: $previousCorrectionId, ')
          ..write('replacementSummaryJson: $replacementSummaryJson, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $DealerProfilesTable dealerProfiles = $DealerProfilesTable(this);
  late final $DevicesTable devices = $DevicesTable(this);
  late final $SystemSettingsTable systemSettings = $SystemSettingsTable(this);
  late final $AccountingPeriodsTable accountingPeriods =
      $AccountingPeriodsTable(this);
  late final $PartiesTable parties = $PartiesTable(this);
  late final $TrucksTable trucks = $TrucksTable(this);
  late final $DriversTable drivers = $DriversTable(this);
  late final $BankAccountsTable bankAccounts = $BankAccountsTable(this);
  late final $DealsTable deals = $DealsTable(this);
  late final $PurchasesTable purchases = $PurchasesTable(this);
  late final $SalesTable sales = $SalesTable(this);
  late final $WeighmentsTable weighments = $WeighmentsTable(this);
  late final $DeliveriesTable deliveries = $DeliveriesTable(this);
  late final $VirtualInventoryLotsTable virtualInventoryLots =
      $VirtualInventoryLotsTable(this);
  late final $PaymentVouchersTable paymentVouchers = $PaymentVouchersTable(
    this,
  );
  late final $ExpenseVouchersTable expenseVouchers = $ExpenseVouchersTable(
    this,
  );
  late final $ExpenseLinesTable expenseLines = $ExpenseLinesTable(this);
  late final $OwnerDrawingsTable ownerDrawings = $OwnerDrawingsTable(this);
  late final $JournalEntriesTable journalEntries = $JournalEntriesTable(this);
  late final $JournalLinesTable journalLines = $JournalLinesTable(this);
  late final $SyncOutboxTable syncOutbox = $SyncOutboxTable(this);
  late final $SyncWatermarksTable syncWatermarks = $SyncWatermarksTable(this);
  late final $InboxDedupTable inboxDedup = $InboxDedupTable(this);
  late final $SyncConflictsTable syncConflicts = $SyncConflictsTable(this);
  late final $SyncDependencyQueueTable syncDependencyQueue =
      $SyncDependencyQueueTable(this);
  late final $AuditLogsTable auditLogs = $AuditLogsTable(this);
  late final $TransactionCorrectionsTable transactionCorrections =
      $TransactionCorrectionsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    dealerProfiles,
    devices,
    systemSettings,
    accountingPeriods,
    parties,
    trucks,
    drivers,
    bankAccounts,
    deals,
    purchases,
    sales,
    weighments,
    deliveries,
    virtualInventoryLots,
    paymentVouchers,
    expenseVouchers,
    expenseLines,
    ownerDrawings,
    journalEntries,
    journalLines,
    syncOutbox,
    syncWatermarks,
    inboxDedup,
    syncConflicts,
    syncDependencyQueue,
    auditLogs,
    transactionCorrections,
  ];
}

typedef $$DealerProfilesTableCreateCompanionBuilder =
    DealerProfilesCompanion Function({
      required String id,
      required String businessName,
      Value<String?> contactPhone,
      Value<String?> address,
      Value<String> currency,
      Value<String> weightUnit,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$DealerProfilesTableUpdateCompanionBuilder =
    DealerProfilesCompanion Function({
      Value<String> id,
      Value<String> businessName,
      Value<String?> contactPhone,
      Value<String?> address,
      Value<String> currency,
      Value<String> weightUnit,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$DealerProfilesTableFilterComposer
    extends Composer<_$AppDatabase, $DealerProfilesTable> {
  $$DealerProfilesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get businessName => $composableBuilder(
    column: $table.businessName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get contactPhone => $composableBuilder(
    column: $table.contactPhone,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get address => $composableBuilder(
    column: $table.address,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get currency => $composableBuilder(
    column: $table.currency,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get weightUnit => $composableBuilder(
    column: $table.weightUnit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DealerProfilesTableOrderingComposer
    extends Composer<_$AppDatabase, $DealerProfilesTable> {
  $$DealerProfilesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get businessName => $composableBuilder(
    column: $table.businessName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contactPhone => $composableBuilder(
    column: $table.contactPhone,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get address => $composableBuilder(
    column: $table.address,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get currency => $composableBuilder(
    column: $table.currency,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get weightUnit => $composableBuilder(
    column: $table.weightUnit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DealerProfilesTableAnnotationComposer
    extends Composer<_$AppDatabase, $DealerProfilesTable> {
  $$DealerProfilesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get businessName => $composableBuilder(
    column: $table.businessName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get contactPhone => $composableBuilder(
    column: $table.contactPhone,
    builder: (column) => column,
  );

  GeneratedColumn<String> get address =>
      $composableBuilder(column: $table.address, builder: (column) => column);

  GeneratedColumn<String> get currency =>
      $composableBuilder(column: $table.currency, builder: (column) => column);

  GeneratedColumn<String> get weightUnit => $composableBuilder(
    column: $table.weightUnit,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$DealerProfilesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DealerProfilesTable,
          DealerProfile,
          $$DealerProfilesTableFilterComposer,
          $$DealerProfilesTableOrderingComposer,
          $$DealerProfilesTableAnnotationComposer,
          $$DealerProfilesTableCreateCompanionBuilder,
          $$DealerProfilesTableUpdateCompanionBuilder,
          (
            DealerProfile,
            BaseReferences<_$AppDatabase, $DealerProfilesTable, DealerProfile>,
          ),
          DealerProfile,
          PrefetchHooks Function()
        > {
  $$DealerProfilesTableTableManager(
    _$AppDatabase db,
    $DealerProfilesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DealerProfilesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DealerProfilesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DealerProfilesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> businessName = const Value.absent(),
                Value<String?> contactPhone = const Value.absent(),
                Value<String?> address = const Value.absent(),
                Value<String> currency = const Value.absent(),
                Value<String> weightUnit = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DealerProfilesCompanion(
                id: id,
                businessName: businessName,
                contactPhone: contactPhone,
                address: address,
                currency: currency,
                weightUnit: weightUnit,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String businessName,
                Value<String?> contactPhone = const Value.absent(),
                Value<String?> address = const Value.absent(),
                Value<String> currency = const Value.absent(),
                Value<String> weightUnit = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => DealerProfilesCompanion.insert(
                id: id,
                businessName: businessName,
                contactPhone: contactPhone,
                address: address,
                currency: currency,
                weightUnit: weightUnit,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DealerProfilesTable, DealerProfile>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $DealerProfilesTable,
                    DealerProfile
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DealerProfilesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DealerProfilesTable,
      DealerProfile,
      $$DealerProfilesTableFilterComposer,
      $$DealerProfilesTableOrderingComposer,
      $$DealerProfilesTableAnnotationComposer,
      $$DealerProfilesTableCreateCompanionBuilder,
      $$DealerProfilesTableUpdateCompanionBuilder,
      (
        DealerProfile,
        BaseReferences<_$AppDatabase, $DealerProfilesTable, DealerProfile>,
      ),
      DealerProfile,
      PrefetchHooks Function()
    >;
typedef $$DevicesTableCreateCompanionBuilder = DevicesCompanion Function({
  required String id,
  required String deviceUuid,
  required String devicePrefix,
  Value<int> nextDealSeq,
  Value<bool> isActive,
  required DateTime createdAt,
  Value<int> rowid,
});
typedef $$DevicesTableUpdateCompanionBuilder = DevicesCompanion Function({
  Value<String> id,
  Value<String> deviceUuid,
  Value<String> devicePrefix,
  Value<int> nextDealSeq,
  Value<bool> isActive,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

class $$DevicesTableFilterComposer
    extends Composer<_$AppDatabase, $DevicesTable> {
  $$DevicesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceUuid => $composableBuilder(
    column: $table.deviceUuid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get devicePrefix => $composableBuilder(
    column: $table.devicePrefix,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get nextDealSeq => $composableBuilder(
    column: $table.nextDealSeq,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isActive => $composableBuilder(
    column: $table.isActive,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DevicesTableOrderingComposer
    extends Composer<_$AppDatabase, $DevicesTable> {
  $$DevicesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceUuid => $composableBuilder(
    column: $table.deviceUuid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get devicePrefix => $composableBuilder(
    column: $table.devicePrefix,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get nextDealSeq => $composableBuilder(
    column: $table.nextDealSeq,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isActive => $composableBuilder(
    column: $table.isActive,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DevicesTableAnnotationComposer
    extends Composer<_$AppDatabase, $DevicesTable> {
  $$DevicesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get deviceUuid => $composableBuilder(
    column: $table.deviceUuid,
    builder: (column) => column,
  );

  GeneratedColumn<String> get devicePrefix => $composableBuilder(
    column: $table.devicePrefix,
    builder: (column) => column,
  );

  GeneratedColumn<int> get nextDealSeq => $composableBuilder(
    column: $table.nextDealSeq,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isActive =>
      $composableBuilder(column: $table.isActive, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$DevicesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DevicesTable,
          Device,
          $$DevicesTableFilterComposer,
          $$DevicesTableOrderingComposer,
          $$DevicesTableAnnotationComposer,
          $$DevicesTableCreateCompanionBuilder,
          $$DevicesTableUpdateCompanionBuilder,
          (Device, BaseReferences<_$AppDatabase, $DevicesTable, Device>),
          Device,
          PrefetchHooks Function()
        > {
  $$DevicesTableTableManager(_$AppDatabase db, $DevicesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DevicesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DevicesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DevicesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> deviceUuid = const Value.absent(),
                Value<String> devicePrefix = const Value.absent(),
                Value<int> nextDealSeq = const Value.absent(),
                Value<bool> isActive = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DevicesCompanion(
                id: id,
                deviceUuid: deviceUuid,
                devicePrefix: devicePrefix,
                nextDealSeq: nextDealSeq,
                isActive: isActive,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String deviceUuid,
                required String devicePrefix,
                Value<int> nextDealSeq = const Value.absent(),
                Value<bool> isActive = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => DevicesCompanion.insert(
                id: id,
                deviceUuid: deviceUuid,
                devicePrefix: devicePrefix,
                nextDealSeq: nextDealSeq,
                isActive: isActive,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DevicesTable, Device>(table),
                  BaseReferences<_$AppDatabase, $DevicesTable, Device>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DevicesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DevicesTable,
      Device,
      $$DevicesTableFilterComposer,
      $$DevicesTableOrderingComposer,
      $$DevicesTableAnnotationComposer,
      $$DevicesTableCreateCompanionBuilder,
      $$DevicesTableUpdateCompanionBuilder,
      (Device, BaseReferences<_$AppDatabase, $DevicesTable, Device>),
      Device,
      PrefetchHooks Function()
    >;
typedef $$SystemSettingsTableCreateCompanionBuilder =
    SystemSettingsCompanion Function({
      required String key,
      required String value,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$SystemSettingsTableUpdateCompanionBuilder =
    SystemSettingsCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$SystemSettingsTableFilterComposer
    extends Composer<_$AppDatabase, $SystemSettingsTable> {
  $$SystemSettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SystemSettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $SystemSettingsTable> {
  $$SystemSettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SystemSettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SystemSettingsTable> {
  $$SystemSettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$SystemSettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SystemSettingsTable,
          SystemSetting,
          $$SystemSettingsTableFilterComposer,
          $$SystemSettingsTableOrderingComposer,
          $$SystemSettingsTableAnnotationComposer,
          $$SystemSettingsTableCreateCompanionBuilder,
          $$SystemSettingsTableUpdateCompanionBuilder,
          (
            SystemSetting,
            BaseReferences<_$AppDatabase, $SystemSettingsTable, SystemSetting>,
          ),
          SystemSetting,
          PrefetchHooks Function()
        > {
  $$SystemSettingsTableTableManager(
    _$AppDatabase db,
    $SystemSettingsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SystemSettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SystemSettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SystemSettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SystemSettingsCompanion(
                key: key,
                value: value,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => SystemSettingsCompanion.insert(
                key: key,
                value: value,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SystemSettingsTable, SystemSetting>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $SystemSettingsTable,
                    SystemSetting
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SystemSettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SystemSettingsTable,
      SystemSetting,
      $$SystemSettingsTableFilterComposer,
      $$SystemSettingsTableOrderingComposer,
      $$SystemSettingsTableAnnotationComposer,
      $$SystemSettingsTableCreateCompanionBuilder,
      $$SystemSettingsTableUpdateCompanionBuilder,
      (
        SystemSetting,
        BaseReferences<_$AppDatabase, $SystemSettingsTable, SystemSetting>,
      ),
      SystemSetting,
      PrefetchHooks Function()
    >;
typedef $$AccountingPeriodsTableCreateCompanionBuilder =
    AccountingPeriodsCompanion Function({
      required String id,
      required String periodName,
      required String startDate,
      required String endDate,
      Value<bool> isClosed,
      Value<DateTime?> closedAt,
      Value<String?> closedBy,
      Value<int> rowid,
    });
typedef $$AccountingPeriodsTableUpdateCompanionBuilder =
    AccountingPeriodsCompanion Function({
      Value<String> id,
      Value<String> periodName,
      Value<String> startDate,
      Value<String> endDate,
      Value<bool> isClosed,
      Value<DateTime?> closedAt,
      Value<String?> closedBy,
      Value<int> rowid,
    });

class $$AccountingPeriodsTableFilterComposer
    extends Composer<_$AppDatabase, $AccountingPeriodsTable> {
  $$AccountingPeriodsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get periodName => $composableBuilder(
    column: $table.periodName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get startDate => $composableBuilder(
    column: $table.startDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get endDate => $composableBuilder(
    column: $table.endDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isClosed => $composableBuilder(
    column: $table.isClosed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get closedAt => $composableBuilder(
    column: $table.closedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get closedBy => $composableBuilder(
    column: $table.closedBy,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AccountingPeriodsTableOrderingComposer
    extends Composer<_$AppDatabase, $AccountingPeriodsTable> {
  $$AccountingPeriodsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get periodName => $composableBuilder(
    column: $table.periodName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get startDate => $composableBuilder(
    column: $table.startDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get endDate => $composableBuilder(
    column: $table.endDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isClosed => $composableBuilder(
    column: $table.isClosed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get closedAt => $composableBuilder(
    column: $table.closedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get closedBy => $composableBuilder(
    column: $table.closedBy,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AccountingPeriodsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AccountingPeriodsTable> {
  $$AccountingPeriodsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get periodName => $composableBuilder(
    column: $table.periodName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get startDate =>
      $composableBuilder(column: $table.startDate, builder: (column) => column);

  GeneratedColumn<String> get endDate =>
      $composableBuilder(column: $table.endDate, builder: (column) => column);

  GeneratedColumn<bool> get isClosed =>
      $composableBuilder(column: $table.isClosed, builder: (column) => column);

  GeneratedColumn<DateTime> get closedAt =>
      $composableBuilder(column: $table.closedAt, builder: (column) => column);

  GeneratedColumn<String> get closedBy =>
      $composableBuilder(column: $table.closedBy, builder: (column) => column);
}

class $$AccountingPeriodsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AccountingPeriodsTable,
          AccountingPeriod,
          $$AccountingPeriodsTableFilterComposer,
          $$AccountingPeriodsTableOrderingComposer,
          $$AccountingPeriodsTableAnnotationComposer,
          $$AccountingPeriodsTableCreateCompanionBuilder,
          $$AccountingPeriodsTableUpdateCompanionBuilder,
          (
            AccountingPeriod,
            BaseReferences<
              _$AppDatabase,
              $AccountingPeriodsTable,
              AccountingPeriod
            >,
          ),
          AccountingPeriod,
          PrefetchHooks Function()
        > {
  $$AccountingPeriodsTableTableManager(
    _$AppDatabase db,
    $AccountingPeriodsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AccountingPeriodsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AccountingPeriodsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AccountingPeriodsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> periodName = const Value.absent(),
                Value<String> startDate = const Value.absent(),
                Value<String> endDate = const Value.absent(),
                Value<bool> isClosed = const Value.absent(),
                Value<DateTime?> closedAt = const Value.absent(),
                Value<String?> closedBy = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AccountingPeriodsCompanion(
                id: id,
                periodName: periodName,
                startDate: startDate,
                endDate: endDate,
                isClosed: isClosed,
                closedAt: closedAt,
                closedBy: closedBy,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String periodName,
                required String startDate,
                required String endDate,
                Value<bool> isClosed = const Value.absent(),
                Value<DateTime?> closedAt = const Value.absent(),
                Value<String?> closedBy = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AccountingPeriodsCompanion.insert(
                id: id,
                periodName: periodName,
                startDate: startDate,
                endDate: endDate,
                isClosed: isClosed,
                closedAt: closedAt,
                closedBy: closedBy,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AccountingPeriodsTable, AccountingPeriod>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $AccountingPeriodsTable,
                    AccountingPeriod
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AccountingPeriodsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AccountingPeriodsTable,
      AccountingPeriod,
      $$AccountingPeriodsTableFilterComposer,
      $$AccountingPeriodsTableOrderingComposer,
      $$AccountingPeriodsTableAnnotationComposer,
      $$AccountingPeriodsTableCreateCompanionBuilder,
      $$AccountingPeriodsTableUpdateCompanionBuilder,
      (
        AccountingPeriod,
        BaseReferences<
          _$AppDatabase,
          $AccountingPeriodsTable,
          AccountingPeriod
        >,
      ),
      AccountingPeriod,
      PrefetchHooks Function()
    >;
typedef $$PartiesTableCreateCompanionBuilder = PartiesCompanion Function({
  required String id,
  required String dealerId,
  required String name,
  required String normalizedName,
  Value<String?> phone,
  Value<String?> email,
  Value<String?> address,
  Value<String?> notes,
  Value<bool> isSupplier,
  Value<bool> isCustomer,
  Value<bool> isTransporter,
  Value<bool> isMiner,
  Value<bool> isServiceProvider,
  Value<DateTime?> archivedAt,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$PartiesTableUpdateCompanionBuilder = PartiesCompanion Function({
  Value<String> id,
  Value<String> dealerId,
  Value<String> name,
  Value<String> normalizedName,
  Value<String?> phone,
  Value<String?> email,
  Value<String?> address,
  Value<String?> notes,
  Value<bool> isSupplier,
  Value<bool> isCustomer,
  Value<bool> isTransporter,
  Value<bool> isMiner,
  Value<bool> isServiceProvider,
  Value<DateTime?> archivedAt,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

final class $$PartiesTableReferences
    extends BaseReferences<_$AppDatabase, $PartiesTable, Party> {
  $$PartiesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$PurchasesTable, List<Purchase>>
  _purchasesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.purchases,
    aliasName: 'parties__id__purchases__supplier_party_id',
  );

  $$PurchasesTableProcessedTableManager get purchasesRefs {
    final manager = $$PurchasesTableTableManager($_db, $_db.purchases).filter(
      (f) => f.supplierPartyId.id.sqlEquals($_itemColumn<String>('id')!),
    );

    final cache = $_typedResult.readTableOrNull(_purchasesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$SalesTable, List<Sale>> _salesRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.sales,
    aliasName: 'parties__id__sales__customer_party_id',
  );

  $$SalesTableProcessedTableManager get salesRefs {
    final manager = $$SalesTableTableManager($_db, $_db.sales).filter(
      (f) => f.customerPartyId.id.sqlEquals($_itemColumn<String>('id')!),
    );

    final cache = $_typedResult.readTableOrNull(_salesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$PaymentVouchersTable, List<PaymentVoucher>>
  _paymentVouchersRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.paymentVouchers,
    aliasName: 'parties__id__payment_vouchers__party_id',
  );

  $$PaymentVouchersTableProcessedTableManager get paymentVouchersRefs {
    final manager = $$PaymentVouchersTableTableManager(
      $_db,
      $_db.paymentVouchers,
    ).filter((f) => f.partyId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _paymentVouchersRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$ExpenseVouchersTable, List<ExpenseVoucher>>
  _expenseVouchersRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.expenseVouchers,
    aliasName: 'parties__id__expense_vouchers__payee_party_id',
  );

  $$ExpenseVouchersTableProcessedTableManager get expenseVouchersRefs {
    final manager = $$ExpenseVouchersTableTableManager(
      $_db,
      $_db.expenseVouchers,
    ).filter((f) => f.payeePartyId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _expenseVouchersRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$JournalLinesTable, List<JournalLine>>
  _journalLinesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.journalLines,
    aliasName: 'parties__id__journal_lines__party_id',
  );

  $$JournalLinesTableProcessedTableManager get journalLinesRefs {
    final manager = $$JournalLinesTableTableManager(
      $_db,
      $_db.journalLines,
    ).filter((f) => f.partyId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_journalLinesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$PartiesTableFilterComposer
    extends Composer<_$AppDatabase, $PartiesTable> {
  $$PartiesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dealerId => $composableBuilder(
    column: $table.dealerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get normalizedName => $composableBuilder(
    column: $table.normalizedName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get phone => $composableBuilder(
    column: $table.phone,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get email => $composableBuilder(
    column: $table.email,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get address => $composableBuilder(
    column: $table.address,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isSupplier => $composableBuilder(
    column: $table.isSupplier,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isCustomer => $composableBuilder(
    column: $table.isCustomer,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isTransporter => $composableBuilder(
    column: $table.isTransporter,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isMiner => $composableBuilder(
    column: $table.isMiner,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isServiceProvider => $composableBuilder(
    column: $table.isServiceProvider,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get archivedAt => $composableBuilder(
    column: $table.archivedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> purchasesRefs(
    Expression<bool> Function($$PurchasesTableFilterComposer f) f,
  ) {
    final $$PurchasesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.purchases,
      getReferencedColumn: (t) => t.supplierPartyId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PurchasesTableFilterComposer(
            $db: $db,
            $table: $db.purchases,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> salesRefs(
    Expression<bool> Function($$SalesTableFilterComposer f) f,
  ) {
    final $$SalesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.sales,
      getReferencedColumn: (t) => t.customerPartyId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SalesTableFilterComposer(
            $db: $db,
            $table: $db.sales,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> paymentVouchersRefs(
    Expression<bool> Function($$PaymentVouchersTableFilterComposer f) f,
  ) {
    final $$PaymentVouchersTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.paymentVouchers,
      getReferencedColumn: (t) => t.partyId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PaymentVouchersTableFilterComposer(
            $db: $db,
            $table: $db.paymentVouchers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> expenseVouchersRefs(
    Expression<bool> Function($$ExpenseVouchersTableFilterComposer f) f,
  ) {
    final $$ExpenseVouchersTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.expenseVouchers,
      getReferencedColumn: (t) => t.payeePartyId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExpenseVouchersTableFilterComposer(
            $db: $db,
            $table: $db.expenseVouchers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> journalLinesRefs(
    Expression<bool> Function($$JournalLinesTableFilterComposer f) f,
  ) {
    final $$JournalLinesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.journalLines,
      getReferencedColumn: (t) => t.partyId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$JournalLinesTableFilterComposer(
            $db: $db,
            $table: $db.journalLines,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$PartiesTableOrderingComposer
    extends Composer<_$AppDatabase, $PartiesTable> {
  $$PartiesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dealerId => $composableBuilder(
    column: $table.dealerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get normalizedName => $composableBuilder(
    column: $table.normalizedName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get phone => $composableBuilder(
    column: $table.phone,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get email => $composableBuilder(
    column: $table.email,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get address => $composableBuilder(
    column: $table.address,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isSupplier => $composableBuilder(
    column: $table.isSupplier,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isCustomer => $composableBuilder(
    column: $table.isCustomer,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isTransporter => $composableBuilder(
    column: $table.isTransporter,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isMiner => $composableBuilder(
    column: $table.isMiner,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isServiceProvider => $composableBuilder(
    column: $table.isServiceProvider,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get archivedAt => $composableBuilder(
    column: $table.archivedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PartiesTableAnnotationComposer
    extends Composer<_$AppDatabase, $PartiesTable> {
  $$PartiesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get dealerId =>
      $composableBuilder(column: $table.dealerId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get normalizedName => $composableBuilder(
    column: $table.normalizedName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get phone =>
      $composableBuilder(column: $table.phone, builder: (column) => column);

  GeneratedColumn<String> get email =>
      $composableBuilder(column: $table.email, builder: (column) => column);

  GeneratedColumn<String> get address =>
      $composableBuilder(column: $table.address, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<bool> get isSupplier => $composableBuilder(
    column: $table.isSupplier,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isCustomer => $composableBuilder(
    column: $table.isCustomer,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isTransporter => $composableBuilder(
    column: $table.isTransporter,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isMiner =>
      $composableBuilder(column: $table.isMiner, builder: (column) => column);

  GeneratedColumn<bool> get isServiceProvider => $composableBuilder(
    column: $table.isServiceProvider,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get archivedAt => $composableBuilder(
    column: $table.archivedAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  Expression<T> purchasesRefs<T extends Object>(
    Expression<T> Function($$PurchasesTableAnnotationComposer a) f,
  ) {
    final $$PurchasesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.purchases,
      getReferencedColumn: (t) => t.supplierPartyId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PurchasesTableAnnotationComposer(
            $db: $db,
            $table: $db.purchases,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> salesRefs<T extends Object>(
    Expression<T> Function($$SalesTableAnnotationComposer a) f,
  ) {
    final $$SalesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.sales,
      getReferencedColumn: (t) => t.customerPartyId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SalesTableAnnotationComposer(
            $db: $db,
            $table: $db.sales,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> paymentVouchersRefs<T extends Object>(
    Expression<T> Function($$PaymentVouchersTableAnnotationComposer a) f,
  ) {
    final $$PaymentVouchersTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.paymentVouchers,
      getReferencedColumn: (t) => t.partyId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PaymentVouchersTableAnnotationComposer(
            $db: $db,
            $table: $db.paymentVouchers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> expenseVouchersRefs<T extends Object>(
    Expression<T> Function($$ExpenseVouchersTableAnnotationComposer a) f,
  ) {
    final $$ExpenseVouchersTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.expenseVouchers,
      getReferencedColumn: (t) => t.payeePartyId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExpenseVouchersTableAnnotationComposer(
            $db: $db,
            $table: $db.expenseVouchers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> journalLinesRefs<T extends Object>(
    Expression<T> Function($$JournalLinesTableAnnotationComposer a) f,
  ) {
    final $$JournalLinesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.journalLines,
      getReferencedColumn: (t) => t.partyId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$JournalLinesTableAnnotationComposer(
            $db: $db,
            $table: $db.journalLines,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$PartiesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PartiesTable,
          Party,
          $$PartiesTableFilterComposer,
          $$PartiesTableOrderingComposer,
          $$PartiesTableAnnotationComposer,
          $$PartiesTableCreateCompanionBuilder,
          $$PartiesTableUpdateCompanionBuilder,
          (Party, $$PartiesTableReferences),
          Party,
          PrefetchHooks Function({
            bool purchasesRefs,
            bool salesRefs,
            bool paymentVouchersRefs,
            bool expenseVouchersRefs,
            bool journalLinesRefs,
          })
        > {
  $$PartiesTableTableManager(_$AppDatabase db, $PartiesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PartiesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PartiesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PartiesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> dealerId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> normalizedName = const Value.absent(),
                Value<String?> phone = const Value.absent(),
                Value<String?> email = const Value.absent(),
                Value<String?> address = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<bool> isSupplier = const Value.absent(),
                Value<bool> isCustomer = const Value.absent(),
                Value<bool> isTransporter = const Value.absent(),
                Value<bool> isMiner = const Value.absent(),
                Value<bool> isServiceProvider = const Value.absent(),
                Value<DateTime?> archivedAt = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PartiesCompanion(
                id: id,
                dealerId: dealerId,
                name: name,
                normalizedName: normalizedName,
                phone: phone,
                email: email,
                address: address,
                notes: notes,
                isSupplier: isSupplier,
                isCustomer: isCustomer,
                isTransporter: isTransporter,
                isMiner: isMiner,
                isServiceProvider: isServiceProvider,
                archivedAt: archivedAt,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String dealerId,
                required String name,
                required String normalizedName,
                Value<String?> phone = const Value.absent(),
                Value<String?> email = const Value.absent(),
                Value<String?> address = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<bool> isSupplier = const Value.absent(),
                Value<bool> isCustomer = const Value.absent(),
                Value<bool> isTransporter = const Value.absent(),
                Value<bool> isMiner = const Value.absent(),
                Value<bool> isServiceProvider = const Value.absent(),
                Value<DateTime?> archivedAt = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => PartiesCompanion.insert(
                id: id,
                dealerId: dealerId,
                name: name,
                normalizedName: normalizedName,
                phone: phone,
                email: email,
                address: address,
                notes: notes,
                isSupplier: isSupplier,
                isCustomer: isCustomer,
                isTransporter: isTransporter,
                isMiner: isMiner,
                isServiceProvider: isServiceProvider,
                archivedAt: archivedAt,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PartiesTable, Party>(table),
                  $$PartiesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                purchasesRefs = false,
                salesRefs = false,
                paymentVouchersRefs = false,
                expenseVouchersRefs = false,
                journalLinesRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (purchasesRefs) db.purchases,
                    if (salesRefs) db.sales,
                    if (paymentVouchersRefs) db.paymentVouchers,
                    if (expenseVouchersRefs) db.expenseVouchers,
                    if (journalLinesRefs) db.journalLines,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (purchasesRefs)
                        await $_getPrefetchedDataByColumns<
                          Party,
                          $PartiesTable,
                          Purchase,
                          $PurchasesTable
                        >(
                          currentTable: table,
                          referencedTable: $$PartiesTableReferences
                              ._purchasesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$PartiesTableReferences(
                                db,
                                table,
                                p0,
                              ).purchasesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'supplier_party_id',
                          typedResults: items,
                        ),
                      if (salesRefs)
                        await $_getPrefetchedDataByColumns<
                          Party,
                          $PartiesTable,
                          Sale,
                          $SalesTable
                        >(
                          currentTable: table,
                          referencedTable: $$PartiesTableReferences
                              ._salesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$PartiesTableReferences(db, table, p0).salesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'customer_party_id',
                          typedResults: items,
                        ),
                      if (paymentVouchersRefs)
                        await $_getPrefetchedDataByColumns<
                          Party,
                          $PartiesTable,
                          PaymentVoucher,
                          $PaymentVouchersTable
                        >(
                          currentTable: table,
                          referencedTable: $$PartiesTableReferences
                              ._paymentVouchersRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$PartiesTableReferences(
                                db,
                                table,
                                p0,
                              ).paymentVouchersRefs,
                          currentColumn: 'id',
                          referencedColumn: 'party_id',
                          typedResults: items,
                        ),
                      if (expenseVouchersRefs)
                        await $_getPrefetchedDataByColumns<
                          Party,
                          $PartiesTable,
                          ExpenseVoucher,
                          $ExpenseVouchersTable
                        >(
                          currentTable: table,
                          referencedTable: $$PartiesTableReferences
                              ._expenseVouchersRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$PartiesTableReferences(
                                db,
                                table,
                                p0,
                              ).expenseVouchersRefs,
                          currentColumn: 'id',
                          referencedColumn: 'payee_party_id',
                          typedResults: items,
                        ),
                      if (journalLinesRefs)
                        await $_getPrefetchedDataByColumns<
                          Party,
                          $PartiesTable,
                          JournalLine,
                          $JournalLinesTable
                        >(
                          currentTable: table,
                          referencedTable: $$PartiesTableReferences
                              ._journalLinesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$PartiesTableReferences(
                                db,
                                table,
                                p0,
                              ).journalLinesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'party_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$PartiesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PartiesTable,
      Party,
      $$PartiesTableFilterComposer,
      $$PartiesTableOrderingComposer,
      $$PartiesTableAnnotationComposer,
      $$PartiesTableCreateCompanionBuilder,
      $$PartiesTableUpdateCompanionBuilder,
      (Party, $$PartiesTableReferences),
      Party,
      PrefetchHooks Function({
        bool purchasesRefs,
        bool salesRefs,
        bool paymentVouchersRefs,
        bool expenseVouchersRefs,
        bool journalLinesRefs,
      })
    >;
typedef $$TrucksTableCreateCompanionBuilder = TrucksCompanion Function({
  required String id,
  required String plateNumber,
  Value<String?> notes,
  Value<DateTime?> archivedAt,
  required DateTime createdAt,
  Value<int> rowid,
});
typedef $$TrucksTableUpdateCompanionBuilder = TrucksCompanion Function({
  Value<String> id,
  Value<String> plateNumber,
  Value<String?> notes,
  Value<DateTime?> archivedAt,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

final class $$TrucksTableReferences
    extends BaseReferences<_$AppDatabase, $TrucksTable, Truck> {
  $$TrucksTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$PurchasesTable, List<Purchase>>
  _purchasesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.purchases,
    aliasName: 'trucks__id__purchases__truck_id',
  );

  $$PurchasesTableProcessedTableManager get purchasesRefs {
    final manager = $$PurchasesTableTableManager(
      $_db,
      $_db.purchases,
    ).filter((f) => f.truckId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_purchasesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$TrucksTableFilterComposer
    extends Composer<_$AppDatabase, $TrucksTable> {
  $$TrucksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get plateNumber => $composableBuilder(
    column: $table.plateNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get archivedAt => $composableBuilder(
    column: $table.archivedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> purchasesRefs(
    Expression<bool> Function($$PurchasesTableFilterComposer f) f,
  ) {
    final $$PurchasesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.purchases,
      getReferencedColumn: (t) => t.truckId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PurchasesTableFilterComposer(
            $db: $db,
            $table: $db.purchases,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$TrucksTableOrderingComposer
    extends Composer<_$AppDatabase, $TrucksTable> {
  $$TrucksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get plateNumber => $composableBuilder(
    column: $table.plateNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get archivedAt => $composableBuilder(
    column: $table.archivedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TrucksTableAnnotationComposer
    extends Composer<_$AppDatabase, $TrucksTable> {
  $$TrucksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get plateNumber => $composableBuilder(
    column: $table.plateNumber,
    builder: (column) => column,
  );

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<DateTime> get archivedAt => $composableBuilder(
    column: $table.archivedAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  Expression<T> purchasesRefs<T extends Object>(
    Expression<T> Function($$PurchasesTableAnnotationComposer a) f,
  ) {
    final $$PurchasesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.purchases,
      getReferencedColumn: (t) => t.truckId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PurchasesTableAnnotationComposer(
            $db: $db,
            $table: $db.purchases,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$TrucksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TrucksTable,
          Truck,
          $$TrucksTableFilterComposer,
          $$TrucksTableOrderingComposer,
          $$TrucksTableAnnotationComposer,
          $$TrucksTableCreateCompanionBuilder,
          $$TrucksTableUpdateCompanionBuilder,
          (Truck, $$TrucksTableReferences),
          Truck,
          PrefetchHooks Function({bool purchasesRefs})
        > {
  $$TrucksTableTableManager(_$AppDatabase db, $TrucksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TrucksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TrucksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TrucksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> plateNumber = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<DateTime?> archivedAt = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TrucksCompanion(
                id: id,
                plateNumber: plateNumber,
                notes: notes,
                archivedAt: archivedAt,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String plateNumber,
                Value<String?> notes = const Value.absent(),
                Value<DateTime?> archivedAt = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => TrucksCompanion.insert(
                id: id,
                plateNumber: plateNumber,
                notes: notes,
                archivedAt: archivedAt,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TrucksTable, Truck>(table),
                  $$TrucksTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({purchasesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (purchasesRefs) db.purchases],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (purchasesRefs)
                    await $_getPrefetchedDataByColumns<
                      Truck,
                      $TrucksTable,
                      Purchase,
                      $PurchasesTable
                    >(
                      currentTable: table,
                      referencedTable: $$TrucksTableReferences
                          ._purchasesRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$TrucksTableReferences(db, table, p0).purchasesRefs,
                      currentColumn: 'id',
                      referencedColumn: 'truck_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$TrucksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TrucksTable,
      Truck,
      $$TrucksTableFilterComposer,
      $$TrucksTableOrderingComposer,
      $$TrucksTableAnnotationComposer,
      $$TrucksTableCreateCompanionBuilder,
      $$TrucksTableUpdateCompanionBuilder,
      (Truck, $$TrucksTableReferences),
      Truck,
      PrefetchHooks Function({bool purchasesRefs})
    >;
typedef $$DriversTableCreateCompanionBuilder = DriversCompanion Function({
  required String id,
  required String name,
  Value<String?> phone,
  Value<String?> cnic,
  Value<String?> notes,
  Value<DateTime?> archivedAt,
  required DateTime createdAt,
  Value<int> rowid,
});
typedef $$DriversTableUpdateCompanionBuilder = DriversCompanion Function({
  Value<String> id,
  Value<String> name,
  Value<String?> phone,
  Value<String?> cnic,
  Value<String?> notes,
  Value<DateTime?> archivedAt,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

final class $$DriversTableReferences
    extends BaseReferences<_$AppDatabase, $DriversTable, Driver> {
  $$DriversTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$PurchasesTable, List<Purchase>>
  _purchasesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.purchases,
    aliasName: 'drivers__id__purchases__driver_id',
  );

  $$PurchasesTableProcessedTableManager get purchasesRefs {
    final manager = $$PurchasesTableTableManager(
      $_db,
      $_db.purchases,
    ).filter((f) => f.driverId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_purchasesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$DriversTableFilterComposer
    extends Composer<_$AppDatabase, $DriversTable> {
  $$DriversTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get phone => $composableBuilder(
    column: $table.phone,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cnic => $composableBuilder(
    column: $table.cnic,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get archivedAt => $composableBuilder(
    column: $table.archivedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> purchasesRefs(
    Expression<bool> Function($$PurchasesTableFilterComposer f) f,
  ) {
    final $$PurchasesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.purchases,
      getReferencedColumn: (t) => t.driverId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PurchasesTableFilterComposer(
            $db: $db,
            $table: $db.purchases,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$DriversTableOrderingComposer
    extends Composer<_$AppDatabase, $DriversTable> {
  $$DriversTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get phone => $composableBuilder(
    column: $table.phone,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cnic => $composableBuilder(
    column: $table.cnic,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get archivedAt => $composableBuilder(
    column: $table.archivedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DriversTableAnnotationComposer
    extends Composer<_$AppDatabase, $DriversTable> {
  $$DriversTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get phone =>
      $composableBuilder(column: $table.phone, builder: (column) => column);

  GeneratedColumn<String> get cnic =>
      $composableBuilder(column: $table.cnic, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<DateTime> get archivedAt => $composableBuilder(
    column: $table.archivedAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  Expression<T> purchasesRefs<T extends Object>(
    Expression<T> Function($$PurchasesTableAnnotationComposer a) f,
  ) {
    final $$PurchasesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.purchases,
      getReferencedColumn: (t) => t.driverId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PurchasesTableAnnotationComposer(
            $db: $db,
            $table: $db.purchases,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$DriversTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DriversTable,
          Driver,
          $$DriversTableFilterComposer,
          $$DriversTableOrderingComposer,
          $$DriversTableAnnotationComposer,
          $$DriversTableCreateCompanionBuilder,
          $$DriversTableUpdateCompanionBuilder,
          (Driver, $$DriversTableReferences),
          Driver,
          PrefetchHooks Function({bool purchasesRefs})
        > {
  $$DriversTableTableManager(_$AppDatabase db, $DriversTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DriversTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DriversTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DriversTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> phone = const Value.absent(),
                Value<String?> cnic = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<DateTime?> archivedAt = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DriversCompanion(
                id: id,
                name: name,
                phone: phone,
                cnic: cnic,
                notes: notes,
                archivedAt: archivedAt,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                Value<String?> phone = const Value.absent(),
                Value<String?> cnic = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<DateTime?> archivedAt = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => DriversCompanion.insert(
                id: id,
                name: name,
                phone: phone,
                cnic: cnic,
                notes: notes,
                archivedAt: archivedAt,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DriversTable, Driver>(table),
                  $$DriversTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({purchasesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (purchasesRefs) db.purchases],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (purchasesRefs)
                    await $_getPrefetchedDataByColumns<
                      Driver,
                      $DriversTable,
                      Purchase,
                      $PurchasesTable
                    >(
                      currentTable: table,
                      referencedTable: $$DriversTableReferences
                          ._purchasesRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$DriversTableReferences(db, table, p0).purchasesRefs,
                      currentColumn: 'id',
                      referencedColumn: 'driver_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$DriversTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DriversTable,
      Driver,
      $$DriversTableFilterComposer,
      $$DriversTableOrderingComposer,
      $$DriversTableAnnotationComposer,
      $$DriversTableCreateCompanionBuilder,
      $$DriversTableUpdateCompanionBuilder,
      (Driver, $$DriversTableReferences),
      Driver,
      PrefetchHooks Function({bool purchasesRefs})
    >;
typedef $$BankAccountsTableCreateCompanionBuilder =
    BankAccountsCompanion Function({
      required String id,
      required String dealerId,
      required String accountType,
      required String accountLabel,
      Value<String?> bankName,
      Value<String?> accountNumber,
      Value<String?> iban,
      Value<String?> branchName,
      Value<bool> isSystemCash,
      Value<DateTime?> archivedAt,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$BankAccountsTableUpdateCompanionBuilder =
    BankAccountsCompanion Function({
      Value<String> id,
      Value<String> dealerId,
      Value<String> accountType,
      Value<String> accountLabel,
      Value<String?> bankName,
      Value<String?> accountNumber,
      Value<String?> iban,
      Value<String?> branchName,
      Value<bool> isSystemCash,
      Value<DateTime?> archivedAt,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

final class $$BankAccountsTableReferences
    extends BaseReferences<_$AppDatabase, $BankAccountsTable, BankAccount> {
  $$BankAccountsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$PaymentVouchersTable, List<PaymentVoucher>>
  _sourceVouchersTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.paymentVouchers,
    aliasName: 'bank_accounts__id__payment_vouchers__account_id',
  );

  $$PaymentVouchersTableProcessedTableManager get sourceVouchers {
    final manager = $$PaymentVouchersTableTableManager(
      $_db,
      $_db.paymentVouchers,
    ).filter((f) => f.accountId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_sourceVouchersTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$PaymentVouchersTable, List<PaymentVoucher>>
  _destinationVouchersTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.paymentVouchers,
    aliasName: 'bank_accounts__id__payment_vouchers__destination_account_id',
  );

  $$PaymentVouchersTableProcessedTableManager get destinationVouchers {
    final manager =
        $$PaymentVouchersTableTableManager($_db, $_db.paymentVouchers).filter(
          (f) =>
              f.destinationAccountId.id.sqlEquals($_itemColumn<String>('id')!),
        );

    final cache = $_typedResult.readTableOrNull(
      _destinationVouchersTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$ExpenseVouchersTable, List<ExpenseVoucher>>
  _expenseVouchersRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.expenseVouchers,
    aliasName: 'bank_accounts__id__expense_vouchers__account_id',
  );

  $$ExpenseVouchersTableProcessedTableManager get expenseVouchersRefs {
    final manager = $$ExpenseVouchersTableTableManager(
      $_db,
      $_db.expenseVouchers,
    ).filter((f) => f.accountId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _expenseVouchersRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$OwnerDrawingsTable, List<OwnerDrawing>>
  _ownerDrawingsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.ownerDrawings,
    aliasName: 'bank_accounts__id__owner_drawings__account_id',
  );

  $$OwnerDrawingsTableProcessedTableManager get ownerDrawingsRefs {
    final manager = $$OwnerDrawingsTableTableManager(
      $_db,
      $_db.ownerDrawings,
    ).filter((f) => f.accountId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_ownerDrawingsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$JournalLinesTable, List<JournalLine>>
  _journalLinesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.journalLines,
    aliasName: 'bank_accounts__id__journal_lines__account_id',
  );

  $$JournalLinesTableProcessedTableManager get journalLinesRefs {
    final manager = $$JournalLinesTableTableManager(
      $_db,
      $_db.journalLines,
    ).filter((f) => f.accountId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_journalLinesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$BankAccountsTableFilterComposer
    extends Composer<_$AppDatabase, $BankAccountsTable> {
  $$BankAccountsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dealerId => $composableBuilder(
    column: $table.dealerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get accountType => $composableBuilder(
    column: $table.accountType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get accountLabel => $composableBuilder(
    column: $table.accountLabel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bankName => $composableBuilder(
    column: $table.bankName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get accountNumber => $composableBuilder(
    column: $table.accountNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get iban => $composableBuilder(
    column: $table.iban,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get branchName => $composableBuilder(
    column: $table.branchName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isSystemCash => $composableBuilder(
    column: $table.isSystemCash,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get archivedAt => $composableBuilder(
    column: $table.archivedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> sourceVouchers(
    Expression<bool> Function($$PaymentVouchersTableFilterComposer f) f,
  ) {
    final $$PaymentVouchersTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.paymentVouchers,
      getReferencedColumn: (t) => t.accountId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PaymentVouchersTableFilterComposer(
            $db: $db,
            $table: $db.paymentVouchers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> destinationVouchers(
    Expression<bool> Function($$PaymentVouchersTableFilterComposer f) f,
  ) {
    final $$PaymentVouchersTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.paymentVouchers,
      getReferencedColumn: (t) => t.destinationAccountId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PaymentVouchersTableFilterComposer(
            $db: $db,
            $table: $db.paymentVouchers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> expenseVouchersRefs(
    Expression<bool> Function($$ExpenseVouchersTableFilterComposer f) f,
  ) {
    final $$ExpenseVouchersTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.expenseVouchers,
      getReferencedColumn: (t) => t.accountId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExpenseVouchersTableFilterComposer(
            $db: $db,
            $table: $db.expenseVouchers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> ownerDrawingsRefs(
    Expression<bool> Function($$OwnerDrawingsTableFilterComposer f) f,
  ) {
    final $$OwnerDrawingsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.ownerDrawings,
      getReferencedColumn: (t) => t.accountId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$OwnerDrawingsTableFilterComposer(
            $db: $db,
            $table: $db.ownerDrawings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> journalLinesRefs(
    Expression<bool> Function($$JournalLinesTableFilterComposer f) f,
  ) {
    final $$JournalLinesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.journalLines,
      getReferencedColumn: (t) => t.accountId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$JournalLinesTableFilterComposer(
            $db: $db,
            $table: $db.journalLines,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$BankAccountsTableOrderingComposer
    extends Composer<_$AppDatabase, $BankAccountsTable> {
  $$BankAccountsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dealerId => $composableBuilder(
    column: $table.dealerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get accountType => $composableBuilder(
    column: $table.accountType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get accountLabel => $composableBuilder(
    column: $table.accountLabel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bankName => $composableBuilder(
    column: $table.bankName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get accountNumber => $composableBuilder(
    column: $table.accountNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get iban => $composableBuilder(
    column: $table.iban,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get branchName => $composableBuilder(
    column: $table.branchName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isSystemCash => $composableBuilder(
    column: $table.isSystemCash,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get archivedAt => $composableBuilder(
    column: $table.archivedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BankAccountsTableAnnotationComposer
    extends Composer<_$AppDatabase, $BankAccountsTable> {
  $$BankAccountsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get dealerId =>
      $composableBuilder(column: $table.dealerId, builder: (column) => column);

  GeneratedColumn<String> get accountType => $composableBuilder(
    column: $table.accountType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get accountLabel => $composableBuilder(
    column: $table.accountLabel,
    builder: (column) => column,
  );

  GeneratedColumn<String> get bankName =>
      $composableBuilder(column: $table.bankName, builder: (column) => column);

  GeneratedColumn<String> get accountNumber => $composableBuilder(
    column: $table.accountNumber,
    builder: (column) => column,
  );

  GeneratedColumn<String> get iban =>
      $composableBuilder(column: $table.iban, builder: (column) => column);

  GeneratedColumn<String> get branchName => $composableBuilder(
    column: $table.branchName,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isSystemCash => $composableBuilder(
    column: $table.isSystemCash,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get archivedAt => $composableBuilder(
    column: $table.archivedAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  Expression<T> sourceVouchers<T extends Object>(
    Expression<T> Function($$PaymentVouchersTableAnnotationComposer a) f,
  ) {
    final $$PaymentVouchersTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.paymentVouchers,
      getReferencedColumn: (t) => t.accountId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PaymentVouchersTableAnnotationComposer(
            $db: $db,
            $table: $db.paymentVouchers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> destinationVouchers<T extends Object>(
    Expression<T> Function($$PaymentVouchersTableAnnotationComposer a) f,
  ) {
    final $$PaymentVouchersTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.paymentVouchers,
      getReferencedColumn: (t) => t.destinationAccountId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PaymentVouchersTableAnnotationComposer(
            $db: $db,
            $table: $db.paymentVouchers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> expenseVouchersRefs<T extends Object>(
    Expression<T> Function($$ExpenseVouchersTableAnnotationComposer a) f,
  ) {
    final $$ExpenseVouchersTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.expenseVouchers,
      getReferencedColumn: (t) => t.accountId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExpenseVouchersTableAnnotationComposer(
            $db: $db,
            $table: $db.expenseVouchers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> ownerDrawingsRefs<T extends Object>(
    Expression<T> Function($$OwnerDrawingsTableAnnotationComposer a) f,
  ) {
    final $$OwnerDrawingsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.ownerDrawings,
      getReferencedColumn: (t) => t.accountId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$OwnerDrawingsTableAnnotationComposer(
            $db: $db,
            $table: $db.ownerDrawings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> journalLinesRefs<T extends Object>(
    Expression<T> Function($$JournalLinesTableAnnotationComposer a) f,
  ) {
    final $$JournalLinesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.journalLines,
      getReferencedColumn: (t) => t.accountId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$JournalLinesTableAnnotationComposer(
            $db: $db,
            $table: $db.journalLines,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$BankAccountsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BankAccountsTable,
          BankAccount,
          $$BankAccountsTableFilterComposer,
          $$BankAccountsTableOrderingComposer,
          $$BankAccountsTableAnnotationComposer,
          $$BankAccountsTableCreateCompanionBuilder,
          $$BankAccountsTableUpdateCompanionBuilder,
          (BankAccount, $$BankAccountsTableReferences),
          BankAccount,
          PrefetchHooks Function({
            bool sourceVouchers,
            bool destinationVouchers,
            bool expenseVouchersRefs,
            bool ownerDrawingsRefs,
            bool journalLinesRefs,
          })
        > {
  $$BankAccountsTableTableManager(_$AppDatabase db, $BankAccountsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BankAccountsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BankAccountsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BankAccountsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> dealerId = const Value.absent(),
                Value<String> accountType = const Value.absent(),
                Value<String> accountLabel = const Value.absent(),
                Value<String?> bankName = const Value.absent(),
                Value<String?> accountNumber = const Value.absent(),
                Value<String?> iban = const Value.absent(),
                Value<String?> branchName = const Value.absent(),
                Value<bool> isSystemCash = const Value.absent(),
                Value<DateTime?> archivedAt = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BankAccountsCompanion(
                id: id,
                dealerId: dealerId,
                accountType: accountType,
                accountLabel: accountLabel,
                bankName: bankName,
                accountNumber: accountNumber,
                iban: iban,
                branchName: branchName,
                isSystemCash: isSystemCash,
                archivedAt: archivedAt,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String dealerId,
                required String accountType,
                required String accountLabel,
                Value<String?> bankName = const Value.absent(),
                Value<String?> accountNumber = const Value.absent(),
                Value<String?> iban = const Value.absent(),
                Value<String?> branchName = const Value.absent(),
                Value<bool> isSystemCash = const Value.absent(),
                Value<DateTime?> archivedAt = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => BankAccountsCompanion.insert(
                id: id,
                dealerId: dealerId,
                accountType: accountType,
                accountLabel: accountLabel,
                bankName: bankName,
                accountNumber: accountNumber,
                iban: iban,
                branchName: branchName,
                isSystemCash: isSystemCash,
                archivedAt: archivedAt,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BankAccountsTable, BankAccount>(table),
                  $$BankAccountsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                sourceVouchers = false,
                destinationVouchers = false,
                expenseVouchersRefs = false,
                ownerDrawingsRefs = false,
                journalLinesRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (sourceVouchers) db.paymentVouchers,
                    if (destinationVouchers) db.paymentVouchers,
                    if (expenseVouchersRefs) db.expenseVouchers,
                    if (ownerDrawingsRefs) db.ownerDrawings,
                    if (journalLinesRefs) db.journalLines,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (sourceVouchers)
                        await $_getPrefetchedDataByColumns<
                          BankAccount,
                          $BankAccountsTable,
                          PaymentVoucher,
                          $PaymentVouchersTable
                        >(
                          currentTable: table,
                          referencedTable: $$BankAccountsTableReferences
                              ._sourceVouchersTable(db),
                          managerFromTypedResult: (p0) =>
                              $$BankAccountsTableReferences(
                                db,
                                table,
                                p0,
                              ).sourceVouchers,
                          currentColumn: 'id',
                          referencedColumn: 'account_id',
                          typedResults: items,
                        ),
                      if (destinationVouchers)
                        await $_getPrefetchedDataByColumns<
                          BankAccount,
                          $BankAccountsTable,
                          PaymentVoucher,
                          $PaymentVouchersTable
                        >(
                          currentTable: table,
                          referencedTable: $$BankAccountsTableReferences
                              ._destinationVouchersTable(db),
                          managerFromTypedResult: (p0) =>
                              $$BankAccountsTableReferences(
                                db,
                                table,
                                p0,
                              ).destinationVouchers,
                          currentColumn: 'id',
                          referencedColumn: 'destination_account_id',
                          typedResults: items,
                        ),
                      if (expenseVouchersRefs)
                        await $_getPrefetchedDataByColumns<
                          BankAccount,
                          $BankAccountsTable,
                          ExpenseVoucher,
                          $ExpenseVouchersTable
                        >(
                          currentTable: table,
                          referencedTable: $$BankAccountsTableReferences
                              ._expenseVouchersRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$BankAccountsTableReferences(
                                db,
                                table,
                                p0,
                              ).expenseVouchersRefs,
                          currentColumn: 'id',
                          referencedColumn: 'account_id',
                          typedResults: items,
                        ),
                      if (ownerDrawingsRefs)
                        await $_getPrefetchedDataByColumns<
                          BankAccount,
                          $BankAccountsTable,
                          OwnerDrawing,
                          $OwnerDrawingsTable
                        >(
                          currentTable: table,
                          referencedTable: $$BankAccountsTableReferences
                              ._ownerDrawingsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$BankAccountsTableReferences(
                                db,
                                table,
                                p0,
                              ).ownerDrawingsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'account_id',
                          typedResults: items,
                        ),
                      if (journalLinesRefs)
                        await $_getPrefetchedDataByColumns<
                          BankAccount,
                          $BankAccountsTable,
                          JournalLine,
                          $JournalLinesTable
                        >(
                          currentTable: table,
                          referencedTable: $$BankAccountsTableReferences
                              ._journalLinesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$BankAccountsTableReferences(
                                db,
                                table,
                                p0,
                              ).journalLinesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'account_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$BankAccountsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BankAccountsTable,
      BankAccount,
      $$BankAccountsTableFilterComposer,
      $$BankAccountsTableOrderingComposer,
      $$BankAccountsTableAnnotationComposer,
      $$BankAccountsTableCreateCompanionBuilder,
      $$BankAccountsTableUpdateCompanionBuilder,
      (BankAccount, $$BankAccountsTableReferences),
      BankAccount,
      PrefetchHooks Function({
        bool sourceVouchers,
        bool destinationVouchers,
        bool expenseVouchersRefs,
        bool ownerDrawingsRefs,
        bool journalLinesRefs,
      })
    >;
typedef $$DealsTableCreateCompanionBuilder = DealsCompanion Function({
  required String id,
  required String dealerId,
  required String dealNumber,
  required String devicePrefix,
  required int localSequence,
  required String status,
  Value<bool> isReversed,
  Value<String?> reversalReason,
  Value<String?> reversalDealId,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<DateTime?> closedAt,
  Value<int> rowid,
});
typedef $$DealsTableUpdateCompanionBuilder = DealsCompanion Function({
  Value<String> id,
  Value<String> dealerId,
  Value<String> dealNumber,
  Value<String> devicePrefix,
  Value<int> localSequence,
  Value<String> status,
  Value<bool> isReversed,
  Value<String?> reversalReason,
  Value<String?> reversalDealId,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<DateTime?> closedAt,
  Value<int> rowid,
});

final class $$DealsTableReferences
    extends BaseReferences<_$AppDatabase, $DealsTable, Deal> {
  $$DealsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$PurchasesTable, List<Purchase>>
  _purchasesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.purchases,
    aliasName: 'deals__id__purchases__deal_id',
  );

  $$PurchasesTableProcessedTableManager get purchasesRefs {
    final manager = $$PurchasesTableTableManager(
      $_db,
      $_db.purchases,
    ).filter((f) => f.dealId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_purchasesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$SalesTable, List<Sale>> _salesRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.sales,
    aliasName: 'deals__id__sales__deal_id',
  );

  $$SalesTableProcessedTableManager get salesRefs {
    final manager = $$SalesTableTableManager(
      $_db,
      $_db.sales,
    ).filter((f) => f.dealId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_salesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$WeighmentsTable, List<Weighment>>
  _weighmentsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.weighments,
    aliasName: 'deals__id__weighments__deal_id',
  );

  $$WeighmentsTableProcessedTableManager get weighmentsRefs {
    final manager = $$WeighmentsTableTableManager(
      $_db,
      $_db.weighments,
    ).filter((f) => f.dealId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_weighmentsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$DeliveriesTable, List<Delivery>>
  _deliveriesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.deliveries,
    aliasName: 'deals__id__deliveries__deal_id',
  );

  $$DeliveriesTableProcessedTableManager get deliveriesRefs {
    final manager = $$DeliveriesTableTableManager(
      $_db,
      $_db.deliveries,
    ).filter((f) => f.dealId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_deliveriesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<
    $VirtualInventoryLotsTable,
    List<VirtualInventoryLot>
  >
  _virtualInventoryLotsRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.virtualInventoryLots,
        aliasName: 'deals__id__virtual_inventory_lots__deal_id',
      );

  $$VirtualInventoryLotsTableProcessedTableManager
  get virtualInventoryLotsRefs {
    final manager = $$VirtualInventoryLotsTableTableManager(
      $_db,
      $_db.virtualInventoryLots,
    ).filter((f) => f.dealId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _virtualInventoryLotsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$PaymentVouchersTable, List<PaymentVoucher>>
  _paymentVouchersRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.paymentVouchers,
    aliasName: 'deals__id__payment_vouchers__deal_id',
  );

  $$PaymentVouchersTableProcessedTableManager get paymentVouchersRefs {
    final manager = $$PaymentVouchersTableTableManager(
      $_db,
      $_db.paymentVouchers,
    ).filter((f) => f.dealId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _paymentVouchersRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$ExpenseLinesTable, List<ExpenseLine>>
  _expenseLinesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.expenseLines,
    aliasName: 'deals__id__expense_lines__deal_id',
  );

  $$ExpenseLinesTableProcessedTableManager get expenseLinesRefs {
    final manager = $$ExpenseLinesTableTableManager(
      $_db,
      $_db.expenseLines,
    ).filter((f) => f.dealId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_expenseLinesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$DealsTableFilterComposer extends Composer<_$AppDatabase, $DealsTable> {
  $$DealsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dealerId => $composableBuilder(
    column: $table.dealerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dealNumber => $composableBuilder(
    column: $table.dealNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get devicePrefix => $composableBuilder(
    column: $table.devicePrefix,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get localSequence => $composableBuilder(
    column: $table.localSequence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isReversed => $composableBuilder(
    column: $table.isReversed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reversalReason => $composableBuilder(
    column: $table.reversalReason,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reversalDealId => $composableBuilder(
    column: $table.reversalDealId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get closedAt => $composableBuilder(
    column: $table.closedAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> purchasesRefs(
    Expression<bool> Function($$PurchasesTableFilterComposer f) f,
  ) {
    final $$PurchasesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.purchases,
      getReferencedColumn: (t) => t.dealId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PurchasesTableFilterComposer(
            $db: $db,
            $table: $db.purchases,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> salesRefs(
    Expression<bool> Function($$SalesTableFilterComposer f) f,
  ) {
    final $$SalesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.sales,
      getReferencedColumn: (t) => t.dealId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SalesTableFilterComposer(
            $db: $db,
            $table: $db.sales,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> weighmentsRefs(
    Expression<bool> Function($$WeighmentsTableFilterComposer f) f,
  ) {
    final $$WeighmentsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.weighments,
      getReferencedColumn: (t) => t.dealId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WeighmentsTableFilterComposer(
            $db: $db,
            $table: $db.weighments,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> deliveriesRefs(
    Expression<bool> Function($$DeliveriesTableFilterComposer f) f,
  ) {
    final $$DeliveriesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.deliveries,
      getReferencedColumn: (t) => t.dealId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DeliveriesTableFilterComposer(
            $db: $db,
            $table: $db.deliveries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> virtualInventoryLotsRefs(
    Expression<bool> Function($$VirtualInventoryLotsTableFilterComposer f) f,
  ) {
    final $$VirtualInventoryLotsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.virtualInventoryLots,
      getReferencedColumn: (t) => t.dealId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$VirtualInventoryLotsTableFilterComposer(
            $db: $db,
            $table: $db.virtualInventoryLots,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> paymentVouchersRefs(
    Expression<bool> Function($$PaymentVouchersTableFilterComposer f) f,
  ) {
    final $$PaymentVouchersTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.paymentVouchers,
      getReferencedColumn: (t) => t.dealId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PaymentVouchersTableFilterComposer(
            $db: $db,
            $table: $db.paymentVouchers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> expenseLinesRefs(
    Expression<bool> Function($$ExpenseLinesTableFilterComposer f) f,
  ) {
    final $$ExpenseLinesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.expenseLines,
      getReferencedColumn: (t) => t.dealId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExpenseLinesTableFilterComposer(
            $db: $db,
            $table: $db.expenseLines,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$DealsTableOrderingComposer
    extends Composer<_$AppDatabase, $DealsTable> {
  $$DealsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dealerId => $composableBuilder(
    column: $table.dealerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dealNumber => $composableBuilder(
    column: $table.dealNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get devicePrefix => $composableBuilder(
    column: $table.devicePrefix,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get localSequence => $composableBuilder(
    column: $table.localSequence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isReversed => $composableBuilder(
    column: $table.isReversed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reversalReason => $composableBuilder(
    column: $table.reversalReason,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reversalDealId => $composableBuilder(
    column: $table.reversalDealId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get closedAt => $composableBuilder(
    column: $table.closedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DealsTableAnnotationComposer
    extends Composer<_$AppDatabase, $DealsTable> {
  $$DealsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get dealerId =>
      $composableBuilder(column: $table.dealerId, builder: (column) => column);

  GeneratedColumn<String> get dealNumber => $composableBuilder(
    column: $table.dealNumber,
    builder: (column) => column,
  );

  GeneratedColumn<String> get devicePrefix => $composableBuilder(
    column: $table.devicePrefix,
    builder: (column) => column,
  );

  GeneratedColumn<int> get localSequence => $composableBuilder(
    column: $table.localSequence,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<bool> get isReversed => $composableBuilder(
    column: $table.isReversed,
    builder: (column) => column,
  );

  GeneratedColumn<String> get reversalReason => $composableBuilder(
    column: $table.reversalReason,
    builder: (column) => column,
  );

  GeneratedColumn<String> get reversalDealId => $composableBuilder(
    column: $table.reversalDealId,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get closedAt =>
      $composableBuilder(column: $table.closedAt, builder: (column) => column);

  Expression<T> purchasesRefs<T extends Object>(
    Expression<T> Function($$PurchasesTableAnnotationComposer a) f,
  ) {
    final $$PurchasesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.purchases,
      getReferencedColumn: (t) => t.dealId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PurchasesTableAnnotationComposer(
            $db: $db,
            $table: $db.purchases,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> salesRefs<T extends Object>(
    Expression<T> Function($$SalesTableAnnotationComposer a) f,
  ) {
    final $$SalesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.sales,
      getReferencedColumn: (t) => t.dealId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SalesTableAnnotationComposer(
            $db: $db,
            $table: $db.sales,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> weighmentsRefs<T extends Object>(
    Expression<T> Function($$WeighmentsTableAnnotationComposer a) f,
  ) {
    final $$WeighmentsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.weighments,
      getReferencedColumn: (t) => t.dealId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WeighmentsTableAnnotationComposer(
            $db: $db,
            $table: $db.weighments,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> deliveriesRefs<T extends Object>(
    Expression<T> Function($$DeliveriesTableAnnotationComposer a) f,
  ) {
    final $$DeliveriesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.deliveries,
      getReferencedColumn: (t) => t.dealId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DeliveriesTableAnnotationComposer(
            $db: $db,
            $table: $db.deliveries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> virtualInventoryLotsRefs<T extends Object>(
    Expression<T> Function($$VirtualInventoryLotsTableAnnotationComposer a) f,
  ) {
    final $$VirtualInventoryLotsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.virtualInventoryLots,
          getReferencedColumn: (t) => t.dealId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$VirtualInventoryLotsTableAnnotationComposer(
                $db: $db,
                $table: $db.virtualInventoryLots,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> paymentVouchersRefs<T extends Object>(
    Expression<T> Function($$PaymentVouchersTableAnnotationComposer a) f,
  ) {
    final $$PaymentVouchersTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.paymentVouchers,
      getReferencedColumn: (t) => t.dealId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PaymentVouchersTableAnnotationComposer(
            $db: $db,
            $table: $db.paymentVouchers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> expenseLinesRefs<T extends Object>(
    Expression<T> Function($$ExpenseLinesTableAnnotationComposer a) f,
  ) {
    final $$ExpenseLinesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.expenseLines,
      getReferencedColumn: (t) => t.dealId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExpenseLinesTableAnnotationComposer(
            $db: $db,
            $table: $db.expenseLines,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$DealsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DealsTable,
          Deal,
          $$DealsTableFilterComposer,
          $$DealsTableOrderingComposer,
          $$DealsTableAnnotationComposer,
          $$DealsTableCreateCompanionBuilder,
          $$DealsTableUpdateCompanionBuilder,
          (Deal, $$DealsTableReferences),
          Deal,
          PrefetchHooks Function({
            bool purchasesRefs,
            bool salesRefs,
            bool weighmentsRefs,
            bool deliveriesRefs,
            bool virtualInventoryLotsRefs,
            bool paymentVouchersRefs,
            bool expenseLinesRefs,
          })
        > {
  $$DealsTableTableManager(_$AppDatabase db, $DealsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DealsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DealsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DealsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> dealerId = const Value.absent(),
                Value<String> dealNumber = const Value.absent(),
                Value<String> devicePrefix = const Value.absent(),
                Value<int> localSequence = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<bool> isReversed = const Value.absent(),
                Value<String?> reversalReason = const Value.absent(),
                Value<String?> reversalDealId = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> closedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DealsCompanion(
                id: id,
                dealerId: dealerId,
                dealNumber: dealNumber,
                devicePrefix: devicePrefix,
                localSequence: localSequence,
                status: status,
                isReversed: isReversed,
                reversalReason: reversalReason,
                reversalDealId: reversalDealId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                closedAt: closedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String dealerId,
                required String dealNumber,
                required String devicePrefix,
                required int localSequence,
                required String status,
                Value<bool> isReversed = const Value.absent(),
                Value<String?> reversalReason = const Value.absent(),
                Value<String?> reversalDealId = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<DateTime?> closedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DealsCompanion.insert(
                id: id,
                dealerId: dealerId,
                dealNumber: dealNumber,
                devicePrefix: devicePrefix,
                localSequence: localSequence,
                status: status,
                isReversed: isReversed,
                reversalReason: reversalReason,
                reversalDealId: reversalDealId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                closedAt: closedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DealsTable, Deal>(table),
                  $$DealsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                purchasesRefs = false,
                salesRefs = false,
                weighmentsRefs = false,
                deliveriesRefs = false,
                virtualInventoryLotsRefs = false,
                paymentVouchersRefs = false,
                expenseLinesRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (purchasesRefs) db.purchases,
                    if (salesRefs) db.sales,
                    if (weighmentsRefs) db.weighments,
                    if (deliveriesRefs) db.deliveries,
                    if (virtualInventoryLotsRefs) db.virtualInventoryLots,
                    if (paymentVouchersRefs) db.paymentVouchers,
                    if (expenseLinesRefs) db.expenseLines,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (purchasesRefs)
                        await $_getPrefetchedDataByColumns<
                          Deal,
                          $DealsTable,
                          Purchase,
                          $PurchasesTable
                        >(
                          currentTable: table,
                          referencedTable: $$DealsTableReferences
                              ._purchasesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$DealsTableReferences(
                                db,
                                table,
                                p0,
                              ).purchasesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'deal_id',
                          typedResults: items,
                        ),
                      if (salesRefs)
                        await $_getPrefetchedDataByColumns<
                          Deal,
                          $DealsTable,
                          Sale,
                          $SalesTable
                        >(
                          currentTable: table,
                          referencedTable: $$DealsTableReferences
                              ._salesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$DealsTableReferences(db, table, p0).salesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'deal_id',
                          typedResults: items,
                        ),
                      if (weighmentsRefs)
                        await $_getPrefetchedDataByColumns<
                          Deal,
                          $DealsTable,
                          Weighment,
                          $WeighmentsTable
                        >(
                          currentTable: table,
                          referencedTable: $$DealsTableReferences
                              ._weighmentsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$DealsTableReferences(
                                db,
                                table,
                                p0,
                              ).weighmentsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'deal_id',
                          typedResults: items,
                        ),
                      if (deliveriesRefs)
                        await $_getPrefetchedDataByColumns<
                          Deal,
                          $DealsTable,
                          Delivery,
                          $DeliveriesTable
                        >(
                          currentTable: table,
                          referencedTable: $$DealsTableReferences
                              ._deliveriesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$DealsTableReferences(
                                db,
                                table,
                                p0,
                              ).deliveriesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'deal_id',
                          typedResults: items,
                        ),
                      if (virtualInventoryLotsRefs)
                        await $_getPrefetchedDataByColumns<
                          Deal,
                          $DealsTable,
                          VirtualInventoryLot,
                          $VirtualInventoryLotsTable
                        >(
                          currentTable: table,
                          referencedTable: $$DealsTableReferences
                              ._virtualInventoryLotsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$DealsTableReferences(
                                db,
                                table,
                                p0,
                              ).virtualInventoryLotsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'deal_id',
                          typedResults: items,
                        ),
                      if (paymentVouchersRefs)
                        await $_getPrefetchedDataByColumns<
                          Deal,
                          $DealsTable,
                          PaymentVoucher,
                          $PaymentVouchersTable
                        >(
                          currentTable: table,
                          referencedTable: $$DealsTableReferences
                              ._paymentVouchersRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$DealsTableReferences(
                                db,
                                table,
                                p0,
                              ).paymentVouchersRefs,
                          currentColumn: 'id',
                          referencedColumn: 'deal_id',
                          typedResults: items,
                        ),
                      if (expenseLinesRefs)
                        await $_getPrefetchedDataByColumns<
                          Deal,
                          $DealsTable,
                          ExpenseLine,
                          $ExpenseLinesTable
                        >(
                          currentTable: table,
                          referencedTable: $$DealsTableReferences
                              ._expenseLinesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$DealsTableReferences(
                                db,
                                table,
                                p0,
                              ).expenseLinesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'deal_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$DealsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DealsTable,
      Deal,
      $$DealsTableFilterComposer,
      $$DealsTableOrderingComposer,
      $$DealsTableAnnotationComposer,
      $$DealsTableCreateCompanionBuilder,
      $$DealsTableUpdateCompanionBuilder,
      (Deal, $$DealsTableReferences),
      Deal,
      PrefetchHooks Function({
        bool purchasesRefs,
        bool salesRefs,
        bool weighmentsRefs,
        bool deliveriesRefs,
        bool virtualInventoryLotsRefs,
        bool paymentVouchersRefs,
        bool expenseLinesRefs,
      })
    >;
typedef $$PurchasesTableCreateCompanionBuilder = PurchasesCompanion Function({
  required String id,
  Value<String?> operationId,
  required String dealId,
  required String supplierPartyId,
  Value<String?> truckId,
  Value<String?> driverId,
  required String purchaseDate,
  required int purchasedWeightKg,
  required int ratePaisaPerMt,
  required int totalAmountPaisa,
  Value<String?> mineName,
  Value<String?> stagedExpensesJson,
  required String status,
  required DateTime createdAt,
  Value<int> rowid,
});
typedef $$PurchasesTableUpdateCompanionBuilder = PurchasesCompanion Function({
  Value<String> id,
  Value<String?> operationId,
  Value<String> dealId,
  Value<String> supplierPartyId,
  Value<String?> truckId,
  Value<String?> driverId,
  Value<String> purchaseDate,
  Value<int> purchasedWeightKg,
  Value<int> ratePaisaPerMt,
  Value<int> totalAmountPaisa,
  Value<String?> mineName,
  Value<String?> stagedExpensesJson,
  Value<String> status,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

final class $$PurchasesTableReferences
    extends BaseReferences<_$AppDatabase, $PurchasesTable, Purchase> {
  $$PurchasesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $DealsTable _dealIdTable(_$AppDatabase db) =>
      db.deals.createAlias('purchases__deal_id__deals__id');

  $$DealsTableProcessedTableManager get dealId {
    final $_column = $_itemColumn<String>('deal_id')!;

    final manager = $$DealsTableTableManager(
      $_db,
      $_db.deals,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_dealIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $PartiesTable _supplierPartyIdTable(_$AppDatabase db) =>
      db.parties.createAlias('purchases__supplier_party_id__parties__id');

  $$PartiesTableProcessedTableManager get supplierPartyId {
    final $_column = $_itemColumn<String>('supplier_party_id')!;

    final manager = $$PartiesTableTableManager(
      $_db,
      $_db.parties,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_supplierPartyIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $TrucksTable _truckIdTable(_$AppDatabase db) =>
      db.trucks.createAlias('purchases__truck_id__trucks__id');

  $$TrucksTableProcessedTableManager? get truckId {
    final $_column = $_itemColumn<String>('truck_id');
    if ($_column == null) return null;
    final manager = $$TrucksTableTableManager(
      $_db,
      $_db.trucks,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_truckIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $DriversTable _driverIdTable(_$AppDatabase db) =>
      db.drivers.createAlias('purchases__driver_id__drivers__id');

  $$DriversTableProcessedTableManager? get driverId {
    final $_column = $_itemColumn<String>('driver_id');
    if ($_column == null) return null;
    final manager = $$DriversTableTableManager(
      $_db,
      $_db.drivers,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_driverIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$PurchasesTableFilterComposer
    extends Composer<_$AppDatabase, $PurchasesTable> {
  $$PurchasesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get purchaseDate => $composableBuilder(
    column: $table.purchaseDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get purchasedWeightKg => $composableBuilder(
    column: $table.purchasedWeightKg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get ratePaisaPerMt => $composableBuilder(
    column: $table.ratePaisaPerMt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get totalAmountPaisa => $composableBuilder(
    column: $table.totalAmountPaisa,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mineName => $composableBuilder(
    column: $table.mineName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get stagedExpensesJson => $composableBuilder(
    column: $table.stagedExpensesJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  $$DealsTableFilterComposer get dealId {
    final $$DealsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.dealId,
      referencedTable: $db.deals,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DealsTableFilterComposer(
            $db: $db,
            $table: $db.deals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$PartiesTableFilterComposer get supplierPartyId {
    final $$PartiesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.supplierPartyId,
      referencedTable: $db.parties,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PartiesTableFilterComposer(
            $db: $db,
            $table: $db.parties,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$TrucksTableFilterComposer get truckId {
    final $$TrucksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.truckId,
      referencedTable: $db.trucks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TrucksTableFilterComposer(
            $db: $db,
            $table: $db.trucks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$DriversTableFilterComposer get driverId {
    final $$DriversTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.driverId,
      referencedTable: $db.drivers,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DriversTableFilterComposer(
            $db: $db,
            $table: $db.drivers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PurchasesTableOrderingComposer
    extends Composer<_$AppDatabase, $PurchasesTable> {
  $$PurchasesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get purchaseDate => $composableBuilder(
    column: $table.purchaseDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get purchasedWeightKg => $composableBuilder(
    column: $table.purchasedWeightKg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get ratePaisaPerMt => $composableBuilder(
    column: $table.ratePaisaPerMt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get totalAmountPaisa => $composableBuilder(
    column: $table.totalAmountPaisa,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mineName => $composableBuilder(
    column: $table.mineName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get stagedExpensesJson => $composableBuilder(
    column: $table.stagedExpensesJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$DealsTableOrderingComposer get dealId {
    final $$DealsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.dealId,
      referencedTable: $db.deals,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DealsTableOrderingComposer(
            $db: $db,
            $table: $db.deals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$PartiesTableOrderingComposer get supplierPartyId {
    final $$PartiesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.supplierPartyId,
      referencedTable: $db.parties,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PartiesTableOrderingComposer(
            $db: $db,
            $table: $db.parties,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$TrucksTableOrderingComposer get truckId {
    final $$TrucksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.truckId,
      referencedTable: $db.trucks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TrucksTableOrderingComposer(
            $db: $db,
            $table: $db.trucks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$DriversTableOrderingComposer get driverId {
    final $$DriversTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.driverId,
      referencedTable: $db.drivers,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DriversTableOrderingComposer(
            $db: $db,
            $table: $db.drivers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PurchasesTableAnnotationComposer
    extends Composer<_$AppDatabase, $PurchasesTable> {
  $$PurchasesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get purchaseDate => $composableBuilder(
    column: $table.purchaseDate,
    builder: (column) => column,
  );

  GeneratedColumn<int> get purchasedWeightKg => $composableBuilder(
    column: $table.purchasedWeightKg,
    builder: (column) => column,
  );

  GeneratedColumn<int> get ratePaisaPerMt => $composableBuilder(
    column: $table.ratePaisaPerMt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get totalAmountPaisa => $composableBuilder(
    column: $table.totalAmountPaisa,
    builder: (column) => column,
  );

  GeneratedColumn<String> get mineName =>
      $composableBuilder(column: $table.mineName, builder: (column) => column);

  GeneratedColumn<String> get stagedExpensesJson => $composableBuilder(
    column: $table.stagedExpensesJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$DealsTableAnnotationComposer get dealId {
    final $$DealsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.dealId,
      referencedTable: $db.deals,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DealsTableAnnotationComposer(
            $db: $db,
            $table: $db.deals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$PartiesTableAnnotationComposer get supplierPartyId {
    final $$PartiesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.supplierPartyId,
      referencedTable: $db.parties,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PartiesTableAnnotationComposer(
            $db: $db,
            $table: $db.parties,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$TrucksTableAnnotationComposer get truckId {
    final $$TrucksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.truckId,
      referencedTable: $db.trucks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TrucksTableAnnotationComposer(
            $db: $db,
            $table: $db.trucks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$DriversTableAnnotationComposer get driverId {
    final $$DriversTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.driverId,
      referencedTable: $db.drivers,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DriversTableAnnotationComposer(
            $db: $db,
            $table: $db.drivers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PurchasesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PurchasesTable,
          Purchase,
          $$PurchasesTableFilterComposer,
          $$PurchasesTableOrderingComposer,
          $$PurchasesTableAnnotationComposer,
          $$PurchasesTableCreateCompanionBuilder,
          $$PurchasesTableUpdateCompanionBuilder,
          (Purchase, $$PurchasesTableReferences),
          Purchase,
          PrefetchHooks Function({
            bool dealId,
            bool supplierPartyId,
            bool truckId,
            bool driverId,
          })
        > {
  $$PurchasesTableTableManager(_$AppDatabase db, $PurchasesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PurchasesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PurchasesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PurchasesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> operationId = const Value.absent(),
                Value<String> dealId = const Value.absent(),
                Value<String> supplierPartyId = const Value.absent(),
                Value<String?> truckId = const Value.absent(),
                Value<String?> driverId = const Value.absent(),
                Value<String> purchaseDate = const Value.absent(),
                Value<int> purchasedWeightKg = const Value.absent(),
                Value<int> ratePaisaPerMt = const Value.absent(),
                Value<int> totalAmountPaisa = const Value.absent(),
                Value<String?> mineName = const Value.absent(),
                Value<String?> stagedExpensesJson = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PurchasesCompanion(
                id: id,
                operationId: operationId,
                dealId: dealId,
                supplierPartyId: supplierPartyId,
                truckId: truckId,
                driverId: driverId,
                purchaseDate: purchaseDate,
                purchasedWeightKg: purchasedWeightKg,
                ratePaisaPerMt: ratePaisaPerMt,
                totalAmountPaisa: totalAmountPaisa,
                mineName: mineName,
                stagedExpensesJson: stagedExpensesJson,
                status: status,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> operationId = const Value.absent(),
                required String dealId,
                required String supplierPartyId,
                Value<String?> truckId = const Value.absent(),
                Value<String?> driverId = const Value.absent(),
                required String purchaseDate,
                required int purchasedWeightKg,
                required int ratePaisaPerMt,
                required int totalAmountPaisa,
                Value<String?> mineName = const Value.absent(),
                Value<String?> stagedExpensesJson = const Value.absent(),
                required String status,
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => PurchasesCompanion.insert(
                id: id,
                operationId: operationId,
                dealId: dealId,
                supplierPartyId: supplierPartyId,
                truckId: truckId,
                driverId: driverId,
                purchaseDate: purchaseDate,
                purchasedWeightKg: purchasedWeightKg,
                ratePaisaPerMt: ratePaisaPerMt,
                totalAmountPaisa: totalAmountPaisa,
                mineName: mineName,
                stagedExpensesJson: stagedExpensesJson,
                status: status,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PurchasesTable, Purchase>(table),
                  $$PurchasesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                dealId = false,
                supplierPartyId = false,
                truckId = false,
                driverId = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (dealId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.dealId,
                            referencedTable: $$PurchasesTableReferences
                                ._dealIdTable(db),
                            referencedColumn: $$PurchasesTableReferences
                                ._dealIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (supplierPartyId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.supplierPartyId,
                            referencedTable: $$PurchasesTableReferences
                                ._supplierPartyIdTable(db),
                            referencedColumn: $$PurchasesTableReferences
                                ._supplierPartyIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (truckId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.truckId,
                            referencedTable: $$PurchasesTableReferences
                                ._truckIdTable(db),
                            referencedColumn: $$PurchasesTableReferences
                                ._truckIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (driverId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.driverId,
                            referencedTable: $$PurchasesTableReferences
                                ._driverIdTable(db),
                            referencedColumn: $$PurchasesTableReferences
                                ._driverIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [];
                  },
                );
              },
        ),
      );
}

typedef $$PurchasesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PurchasesTable,
      Purchase,
      $$PurchasesTableFilterComposer,
      $$PurchasesTableOrderingComposer,
      $$PurchasesTableAnnotationComposer,
      $$PurchasesTableCreateCompanionBuilder,
      $$PurchasesTableUpdateCompanionBuilder,
      (Purchase, $$PurchasesTableReferences),
      Purchase,
      PrefetchHooks Function({
        bool dealId,
        bool supplierPartyId,
        bool truckId,
        bool driverId,
      })
    >;
typedef $$SalesTableCreateCompanionBuilder = SalesCompanion Function({
  required String id,
  Value<String?> operationId,
  required String dealId,
  required String customerPartyId,
  required String saleDate,
  required int soldWeightKg,
  required int ratePaisaPerMt,
  required int totalAmountPaisa,
  Value<String?> mineNo,
  required String status,
  required String paymentStatus,
  required DateTime createdAt,
  Value<int> rowid,
});
typedef $$SalesTableUpdateCompanionBuilder = SalesCompanion Function({
  Value<String> id,
  Value<String?> operationId,
  Value<String> dealId,
  Value<String> customerPartyId,
  Value<String> saleDate,
  Value<int> soldWeightKg,
  Value<int> ratePaisaPerMt,
  Value<int> totalAmountPaisa,
  Value<String?> mineNo,
  Value<String> status,
  Value<String> paymentStatus,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

final class $$SalesTableReferences
    extends BaseReferences<_$AppDatabase, $SalesTable, Sale> {
  $$SalesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $DealsTable _dealIdTable(_$AppDatabase db) =>
      db.deals.createAlias('sales__deal_id__deals__id');

  $$DealsTableProcessedTableManager get dealId {
    final $_column = $_itemColumn<String>('deal_id')!;

    final manager = $$DealsTableTableManager(
      $_db,
      $_db.deals,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_dealIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $PartiesTable _customerPartyIdTable(_$AppDatabase db) =>
      db.parties.createAlias('sales__customer_party_id__parties__id');

  $$PartiesTableProcessedTableManager get customerPartyId {
    final $_column = $_itemColumn<String>('customer_party_id')!;

    final manager = $$PartiesTableTableManager(
      $_db,
      $_db.parties,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_customerPartyIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$SalesTableFilterComposer extends Composer<_$AppDatabase, $SalesTable> {
  $$SalesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get saleDate => $composableBuilder(
    column: $table.saleDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get soldWeightKg => $composableBuilder(
    column: $table.soldWeightKg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get ratePaisaPerMt => $composableBuilder(
    column: $table.ratePaisaPerMt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get totalAmountPaisa => $composableBuilder(
    column: $table.totalAmountPaisa,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mineNo => $composableBuilder(
    column: $table.mineNo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get paymentStatus => $composableBuilder(
    column: $table.paymentStatus,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  $$DealsTableFilterComposer get dealId {
    final $$DealsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.dealId,
      referencedTable: $db.deals,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DealsTableFilterComposer(
            $db: $db,
            $table: $db.deals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$PartiesTableFilterComposer get customerPartyId {
    final $$PartiesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.customerPartyId,
      referencedTable: $db.parties,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PartiesTableFilterComposer(
            $db: $db,
            $table: $db.parties,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SalesTableOrderingComposer
    extends Composer<_$AppDatabase, $SalesTable> {
  $$SalesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get saleDate => $composableBuilder(
    column: $table.saleDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get soldWeightKg => $composableBuilder(
    column: $table.soldWeightKg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get ratePaisaPerMt => $composableBuilder(
    column: $table.ratePaisaPerMt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get totalAmountPaisa => $composableBuilder(
    column: $table.totalAmountPaisa,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mineNo => $composableBuilder(
    column: $table.mineNo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get paymentStatus => $composableBuilder(
    column: $table.paymentStatus,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$DealsTableOrderingComposer get dealId {
    final $$DealsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.dealId,
      referencedTable: $db.deals,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DealsTableOrderingComposer(
            $db: $db,
            $table: $db.deals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$PartiesTableOrderingComposer get customerPartyId {
    final $$PartiesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.customerPartyId,
      referencedTable: $db.parties,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PartiesTableOrderingComposer(
            $db: $db,
            $table: $db.parties,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SalesTableAnnotationComposer
    extends Composer<_$AppDatabase, $SalesTable> {
  $$SalesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get saleDate =>
      $composableBuilder(column: $table.saleDate, builder: (column) => column);

  GeneratedColumn<int> get soldWeightKg => $composableBuilder(
    column: $table.soldWeightKg,
    builder: (column) => column,
  );

  GeneratedColumn<int> get ratePaisaPerMt => $composableBuilder(
    column: $table.ratePaisaPerMt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get totalAmountPaisa => $composableBuilder(
    column: $table.totalAmountPaisa,
    builder: (column) => column,
  );

  GeneratedColumn<String> get mineNo =>
      $composableBuilder(column: $table.mineNo, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get paymentStatus => $composableBuilder(
    column: $table.paymentStatus,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$DealsTableAnnotationComposer get dealId {
    final $$DealsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.dealId,
      referencedTable: $db.deals,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DealsTableAnnotationComposer(
            $db: $db,
            $table: $db.deals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$PartiesTableAnnotationComposer get customerPartyId {
    final $$PartiesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.customerPartyId,
      referencedTable: $db.parties,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PartiesTableAnnotationComposer(
            $db: $db,
            $table: $db.parties,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SalesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SalesTable,
          Sale,
          $$SalesTableFilterComposer,
          $$SalesTableOrderingComposer,
          $$SalesTableAnnotationComposer,
          $$SalesTableCreateCompanionBuilder,
          $$SalesTableUpdateCompanionBuilder,
          (Sale, $$SalesTableReferences),
          Sale,
          PrefetchHooks Function({bool dealId, bool customerPartyId})
        > {
  $$SalesTableTableManager(_$AppDatabase db, $SalesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SalesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SalesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SalesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> operationId = const Value.absent(),
                Value<String> dealId = const Value.absent(),
                Value<String> customerPartyId = const Value.absent(),
                Value<String> saleDate = const Value.absent(),
                Value<int> soldWeightKg = const Value.absent(),
                Value<int> ratePaisaPerMt = const Value.absent(),
                Value<int> totalAmountPaisa = const Value.absent(),
                Value<String?> mineNo = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> paymentStatus = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SalesCompanion(
                id: id,
                operationId: operationId,
                dealId: dealId,
                customerPartyId: customerPartyId,
                saleDate: saleDate,
                soldWeightKg: soldWeightKg,
                ratePaisaPerMt: ratePaisaPerMt,
                totalAmountPaisa: totalAmountPaisa,
                mineNo: mineNo,
                status: status,
                paymentStatus: paymentStatus,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> operationId = const Value.absent(),
                required String dealId,
                required String customerPartyId,
                required String saleDate,
                required int soldWeightKg,
                required int ratePaisaPerMt,
                required int totalAmountPaisa,
                Value<String?> mineNo = const Value.absent(),
                required String status,
                required String paymentStatus,
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => SalesCompanion.insert(
                id: id,
                operationId: operationId,
                dealId: dealId,
                customerPartyId: customerPartyId,
                saleDate: saleDate,
                soldWeightKg: soldWeightKg,
                ratePaisaPerMt: ratePaisaPerMt,
                totalAmountPaisa: totalAmountPaisa,
                mineNo: mineNo,
                status: status,
                paymentStatus: paymentStatus,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SalesTable, Sale>(table),
                  $$SalesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({dealId = false, customerPartyId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (dealId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.dealId,
                        referencedTable: $$SalesTableReferences._dealIdTable(
                          db,
                        ),
                        referencedColumn: $$SalesTableReferences
                            ._dealIdTable(db)
                            .id,
                      ) as T;
                    }
                    if (customerPartyId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.customerPartyId,
                        referencedTable: $$SalesTableReferences
                            ._customerPartyIdTable(db),
                        referencedColumn: $$SalesTableReferences
                            ._customerPartyIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$SalesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SalesTable,
      Sale,
      $$SalesTableFilterComposer,
      $$SalesTableOrderingComposer,
      $$SalesTableAnnotationComposer,
      $$SalesTableCreateCompanionBuilder,
      $$SalesTableUpdateCompanionBuilder,
      (Sale, $$SalesTableReferences),
      Sale,
      PrefetchHooks Function({bool dealId, bool customerPartyId})
    >;
typedef $$WeighmentsTableCreateCompanionBuilder = WeighmentsCompanion Function({
  required String id,
  required String dealId,
  Value<int?> grossWeightKg,
  Value<int?> tareWeightKg,
  required int netWeightKg,
  Value<int> shortageKg,
  required String weighmentDate,
  Value<String?> scaleName,
  Value<String?> slipNumber,
  required DateTime createdAt,
  Value<int> rowid,
});
typedef $$WeighmentsTableUpdateCompanionBuilder = WeighmentsCompanion Function({
  Value<String> id,
  Value<String> dealId,
  Value<int?> grossWeightKg,
  Value<int?> tareWeightKg,
  Value<int> netWeightKg,
  Value<int> shortageKg,
  Value<String> weighmentDate,
  Value<String?> scaleName,
  Value<String?> slipNumber,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

final class $$WeighmentsTableReferences
    extends BaseReferences<_$AppDatabase, $WeighmentsTable, Weighment> {
  $$WeighmentsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $DealsTable _dealIdTable(_$AppDatabase db) =>
      db.deals.createAlias('weighments__deal_id__deals__id');

  $$DealsTableProcessedTableManager get dealId {
    final $_column = $_itemColumn<String>('deal_id')!;

    final manager = $$DealsTableTableManager(
      $_db,
      $_db.deals,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_dealIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$WeighmentsTableFilterComposer
    extends Composer<_$AppDatabase, $WeighmentsTable> {
  $$WeighmentsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get grossWeightKg => $composableBuilder(
    column: $table.grossWeightKg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get tareWeightKg => $composableBuilder(
    column: $table.tareWeightKg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get netWeightKg => $composableBuilder(
    column: $table.netWeightKg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get shortageKg => $composableBuilder(
    column: $table.shortageKg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get weighmentDate => $composableBuilder(
    column: $table.weighmentDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get scaleName => $composableBuilder(
    column: $table.scaleName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get slipNumber => $composableBuilder(
    column: $table.slipNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  $$DealsTableFilterComposer get dealId {
    final $$DealsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.dealId,
      referencedTable: $db.deals,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DealsTableFilterComposer(
            $db: $db,
            $table: $db.deals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$WeighmentsTableOrderingComposer
    extends Composer<_$AppDatabase, $WeighmentsTable> {
  $$WeighmentsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get grossWeightKg => $composableBuilder(
    column: $table.grossWeightKg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get tareWeightKg => $composableBuilder(
    column: $table.tareWeightKg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get netWeightKg => $composableBuilder(
    column: $table.netWeightKg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get shortageKg => $composableBuilder(
    column: $table.shortageKg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get weighmentDate => $composableBuilder(
    column: $table.weighmentDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get scaleName => $composableBuilder(
    column: $table.scaleName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get slipNumber => $composableBuilder(
    column: $table.slipNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$DealsTableOrderingComposer get dealId {
    final $$DealsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.dealId,
      referencedTable: $db.deals,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DealsTableOrderingComposer(
            $db: $db,
            $table: $db.deals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$WeighmentsTableAnnotationComposer
    extends Composer<_$AppDatabase, $WeighmentsTable> {
  $$WeighmentsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get grossWeightKg => $composableBuilder(
    column: $table.grossWeightKg,
    builder: (column) => column,
  );

  GeneratedColumn<int> get tareWeightKg => $composableBuilder(
    column: $table.tareWeightKg,
    builder: (column) => column,
  );

  GeneratedColumn<int> get netWeightKg => $composableBuilder(
    column: $table.netWeightKg,
    builder: (column) => column,
  );

  GeneratedColumn<int> get shortageKg => $composableBuilder(
    column: $table.shortageKg,
    builder: (column) => column,
  );

  GeneratedColumn<String> get weighmentDate => $composableBuilder(
    column: $table.weighmentDate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get scaleName =>
      $composableBuilder(column: $table.scaleName, builder: (column) => column);

  GeneratedColumn<String> get slipNumber => $composableBuilder(
    column: $table.slipNumber,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$DealsTableAnnotationComposer get dealId {
    final $$DealsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.dealId,
      referencedTable: $db.deals,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DealsTableAnnotationComposer(
            $db: $db,
            $table: $db.deals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$WeighmentsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $WeighmentsTable,
          Weighment,
          $$WeighmentsTableFilterComposer,
          $$WeighmentsTableOrderingComposer,
          $$WeighmentsTableAnnotationComposer,
          $$WeighmentsTableCreateCompanionBuilder,
          $$WeighmentsTableUpdateCompanionBuilder,
          (Weighment, $$WeighmentsTableReferences),
          Weighment,
          PrefetchHooks Function({bool dealId})
        > {
  $$WeighmentsTableTableManager(_$AppDatabase db, $WeighmentsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WeighmentsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WeighmentsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WeighmentsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> dealId = const Value.absent(),
                Value<int?> grossWeightKg = const Value.absent(),
                Value<int?> tareWeightKg = const Value.absent(),
                Value<int> netWeightKg = const Value.absent(),
                Value<int> shortageKg = const Value.absent(),
                Value<String> weighmentDate = const Value.absent(),
                Value<String?> scaleName = const Value.absent(),
                Value<String?> slipNumber = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WeighmentsCompanion(
                id: id,
                dealId: dealId,
                grossWeightKg: grossWeightKg,
                tareWeightKg: tareWeightKg,
                netWeightKg: netWeightKg,
                shortageKg: shortageKg,
                weighmentDate: weighmentDate,
                scaleName: scaleName,
                slipNumber: slipNumber,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String dealId,
                Value<int?> grossWeightKg = const Value.absent(),
                Value<int?> tareWeightKg = const Value.absent(),
                required int netWeightKg,
                Value<int> shortageKg = const Value.absent(),
                required String weighmentDate,
                Value<String?> scaleName = const Value.absent(),
                Value<String?> slipNumber = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => WeighmentsCompanion.insert(
                id: id,
                dealId: dealId,
                grossWeightKg: grossWeightKg,
                tareWeightKg: tareWeightKg,
                netWeightKg: netWeightKg,
                shortageKg: shortageKg,
                weighmentDate: weighmentDate,
                scaleName: scaleName,
                slipNumber: slipNumber,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$WeighmentsTable, Weighment>(table),
                  $$WeighmentsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({dealId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (dealId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.dealId,
                        referencedTable: $$WeighmentsTableReferences
                            ._dealIdTable(db),
                        referencedColumn: $$WeighmentsTableReferences
                            ._dealIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$WeighmentsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $WeighmentsTable,
      Weighment,
      $$WeighmentsTableFilterComposer,
      $$WeighmentsTableOrderingComposer,
      $$WeighmentsTableAnnotationComposer,
      $$WeighmentsTableCreateCompanionBuilder,
      $$WeighmentsTableUpdateCompanionBuilder,
      (Weighment, $$WeighmentsTableReferences),
      Weighment,
      PrefetchHooks Function({bool dealId})
    >;
typedef $$DeliveriesTableCreateCompanionBuilder = DeliveriesCompanion Function({
  required String id,
  required String dealId,
  required int deliveredWeightKg,
  Value<int> shortageKg,
  required String deliveryDate,
  required String status,
  Value<String?> receiverName,
  Value<String?> destinationLocation,
  Value<String?> receivingSlipNumber,
  Value<String?> notes,
  required DateTime confirmedAt,
  required DateTime createdAt,
  Value<int> rowid,
});
typedef $$DeliveriesTableUpdateCompanionBuilder = DeliveriesCompanion Function({
  Value<String> id,
  Value<String> dealId,
  Value<int> deliveredWeightKg,
  Value<int> shortageKg,
  Value<String> deliveryDate,
  Value<String> status,
  Value<String?> receiverName,
  Value<String?> destinationLocation,
  Value<String?> receivingSlipNumber,
  Value<String?> notes,
  Value<DateTime> confirmedAt,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

final class $$DeliveriesTableReferences
    extends BaseReferences<_$AppDatabase, $DeliveriesTable, Delivery> {
  $$DeliveriesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $DealsTable _dealIdTable(_$AppDatabase db) =>
      db.deals.createAlias('deliveries__deal_id__deals__id');

  $$DealsTableProcessedTableManager get dealId {
    final $_column = $_itemColumn<String>('deal_id')!;

    final manager = $$DealsTableTableManager(
      $_db,
      $_db.deals,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_dealIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$DeliveriesTableFilterComposer
    extends Composer<_$AppDatabase, $DeliveriesTable> {
  $$DeliveriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deliveredWeightKg => $composableBuilder(
    column: $table.deliveredWeightKg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get shortageKg => $composableBuilder(
    column: $table.shortageKg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deliveryDate => $composableBuilder(
    column: $table.deliveryDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get receiverName => $composableBuilder(
    column: $table.receiverName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get destinationLocation => $composableBuilder(
    column: $table.destinationLocation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get receivingSlipNumber => $composableBuilder(
    column: $table.receivingSlipNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get confirmedAt => $composableBuilder(
    column: $table.confirmedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  $$DealsTableFilterComposer get dealId {
    final $$DealsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.dealId,
      referencedTable: $db.deals,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DealsTableFilterComposer(
            $db: $db,
            $table: $db.deals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DeliveriesTableOrderingComposer
    extends Composer<_$AppDatabase, $DeliveriesTable> {
  $$DeliveriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deliveredWeightKg => $composableBuilder(
    column: $table.deliveredWeightKg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get shortageKg => $composableBuilder(
    column: $table.shortageKg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deliveryDate => $composableBuilder(
    column: $table.deliveryDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get receiverName => $composableBuilder(
    column: $table.receiverName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get destinationLocation => $composableBuilder(
    column: $table.destinationLocation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get receivingSlipNumber => $composableBuilder(
    column: $table.receivingSlipNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get confirmedAt => $composableBuilder(
    column: $table.confirmedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$DealsTableOrderingComposer get dealId {
    final $$DealsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.dealId,
      referencedTable: $db.deals,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DealsTableOrderingComposer(
            $db: $db,
            $table: $db.deals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DeliveriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $DeliveriesTable> {
  $$DeliveriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get deliveredWeightKg => $composableBuilder(
    column: $table.deliveredWeightKg,
    builder: (column) => column,
  );

  GeneratedColumn<int> get shortageKg => $composableBuilder(
    column: $table.shortageKg,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deliveryDate => $composableBuilder(
    column: $table.deliveryDate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get receiverName => $composableBuilder(
    column: $table.receiverName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get destinationLocation => $composableBuilder(
    column: $table.destinationLocation,
    builder: (column) => column,
  );

  GeneratedColumn<String> get receivingSlipNumber => $composableBuilder(
    column: $table.receivingSlipNumber,
    builder: (column) => column,
  );

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<DateTime> get confirmedAt => $composableBuilder(
    column: $table.confirmedAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$DealsTableAnnotationComposer get dealId {
    final $$DealsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.dealId,
      referencedTable: $db.deals,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DealsTableAnnotationComposer(
            $db: $db,
            $table: $db.deals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DeliveriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DeliveriesTable,
          Delivery,
          $$DeliveriesTableFilterComposer,
          $$DeliveriesTableOrderingComposer,
          $$DeliveriesTableAnnotationComposer,
          $$DeliveriesTableCreateCompanionBuilder,
          $$DeliveriesTableUpdateCompanionBuilder,
          (Delivery, $$DeliveriesTableReferences),
          Delivery,
          PrefetchHooks Function({bool dealId})
        > {
  $$DeliveriesTableTableManager(_$AppDatabase db, $DeliveriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DeliveriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DeliveriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DeliveriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> dealId = const Value.absent(),
                Value<int> deliveredWeightKg = const Value.absent(),
                Value<int> shortageKg = const Value.absent(),
                Value<String> deliveryDate = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> receiverName = const Value.absent(),
                Value<String?> destinationLocation = const Value.absent(),
                Value<String?> receivingSlipNumber = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<DateTime> confirmedAt = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DeliveriesCompanion(
                id: id,
                dealId: dealId,
                deliveredWeightKg: deliveredWeightKg,
                shortageKg: shortageKg,
                deliveryDate: deliveryDate,
                status: status,
                receiverName: receiverName,
                destinationLocation: destinationLocation,
                receivingSlipNumber: receivingSlipNumber,
                notes: notes,
                confirmedAt: confirmedAt,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String dealId,
                required int deliveredWeightKg,
                Value<int> shortageKg = const Value.absent(),
                required String deliveryDate,
                required String status,
                Value<String?> receiverName = const Value.absent(),
                Value<String?> destinationLocation = const Value.absent(),
                Value<String?> receivingSlipNumber = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                required DateTime confirmedAt,
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => DeliveriesCompanion.insert(
                id: id,
                dealId: dealId,
                deliveredWeightKg: deliveredWeightKg,
                shortageKg: shortageKg,
                deliveryDate: deliveryDate,
                status: status,
                receiverName: receiverName,
                destinationLocation: destinationLocation,
                receivingSlipNumber: receivingSlipNumber,
                notes: notes,
                confirmedAt: confirmedAt,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DeliveriesTable, Delivery>(table),
                  $$DeliveriesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({dealId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (dealId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.dealId,
                        referencedTable: $$DeliveriesTableReferences
                            ._dealIdTable(db),
                        referencedColumn: $$DeliveriesTableReferences
                            ._dealIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$DeliveriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DeliveriesTable,
      Delivery,
      $$DeliveriesTableFilterComposer,
      $$DeliveriesTableOrderingComposer,
      $$DeliveriesTableAnnotationComposer,
      $$DeliveriesTableCreateCompanionBuilder,
      $$DeliveriesTableUpdateCompanionBuilder,
      (Delivery, $$DeliveriesTableReferences),
      Delivery,
      PrefetchHooks Function({bool dealId})
    >;
typedef $$VirtualInventoryLotsTableCreateCompanionBuilder =
    VirtualInventoryLotsCompanion Function({
      required String id,
      required String dealId,
      required int weightKg,
      required int costBasisPaisa,
      Value<bool> isReleased,
      Value<DateTime?> releasedAt,
      Value<int?> cogsAmountPaisa,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$VirtualInventoryLotsTableUpdateCompanionBuilder =
    VirtualInventoryLotsCompanion Function({
      Value<String> id,
      Value<String> dealId,
      Value<int> weightKg,
      Value<int> costBasisPaisa,
      Value<bool> isReleased,
      Value<DateTime?> releasedAt,
      Value<int?> cogsAmountPaisa,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

final class $$VirtualInventoryLotsTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $VirtualInventoryLotsTable,
          VirtualInventoryLot
        > {
  $$VirtualInventoryLotsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $DealsTable _dealIdTable(_$AppDatabase db) =>
      db.deals.createAlias('virtual_inventory_lots__deal_id__deals__id');

  $$DealsTableProcessedTableManager get dealId {
    final $_column = $_itemColumn<String>('deal_id')!;

    final manager = $$DealsTableTableManager(
      $_db,
      $_db.deals,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_dealIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$VirtualInventoryLotsTableFilterComposer
    extends Composer<_$AppDatabase, $VirtualInventoryLotsTable> {
  $$VirtualInventoryLotsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get weightKg => $composableBuilder(
    column: $table.weightKg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get costBasisPaisa => $composableBuilder(
    column: $table.costBasisPaisa,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isReleased => $composableBuilder(
    column: $table.isReleased,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get releasedAt => $composableBuilder(
    column: $table.releasedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get cogsAmountPaisa => $composableBuilder(
    column: $table.cogsAmountPaisa,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  $$DealsTableFilterComposer get dealId {
    final $$DealsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.dealId,
      referencedTable: $db.deals,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DealsTableFilterComposer(
            $db: $db,
            $table: $db.deals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$VirtualInventoryLotsTableOrderingComposer
    extends Composer<_$AppDatabase, $VirtualInventoryLotsTable> {
  $$VirtualInventoryLotsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get weightKg => $composableBuilder(
    column: $table.weightKg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get costBasisPaisa => $composableBuilder(
    column: $table.costBasisPaisa,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isReleased => $composableBuilder(
    column: $table.isReleased,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get releasedAt => $composableBuilder(
    column: $table.releasedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get cogsAmountPaisa => $composableBuilder(
    column: $table.cogsAmountPaisa,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$DealsTableOrderingComposer get dealId {
    final $$DealsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.dealId,
      referencedTable: $db.deals,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DealsTableOrderingComposer(
            $db: $db,
            $table: $db.deals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$VirtualInventoryLotsTableAnnotationComposer
    extends Composer<_$AppDatabase, $VirtualInventoryLotsTable> {
  $$VirtualInventoryLotsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get weightKg =>
      $composableBuilder(column: $table.weightKg, builder: (column) => column);

  GeneratedColumn<int> get costBasisPaisa => $composableBuilder(
    column: $table.costBasisPaisa,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isReleased => $composableBuilder(
    column: $table.isReleased,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get releasedAt => $composableBuilder(
    column: $table.releasedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get cogsAmountPaisa => $composableBuilder(
    column: $table.cogsAmountPaisa,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$DealsTableAnnotationComposer get dealId {
    final $$DealsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.dealId,
      referencedTable: $db.deals,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DealsTableAnnotationComposer(
            $db: $db,
            $table: $db.deals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$VirtualInventoryLotsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $VirtualInventoryLotsTable,
          VirtualInventoryLot,
          $$VirtualInventoryLotsTableFilterComposer,
          $$VirtualInventoryLotsTableOrderingComposer,
          $$VirtualInventoryLotsTableAnnotationComposer,
          $$VirtualInventoryLotsTableCreateCompanionBuilder,
          $$VirtualInventoryLotsTableUpdateCompanionBuilder,
          (VirtualInventoryLot, $$VirtualInventoryLotsTableReferences),
          VirtualInventoryLot,
          PrefetchHooks Function({bool dealId})
        > {
  $$VirtualInventoryLotsTableTableManager(
    _$AppDatabase db,
    $VirtualInventoryLotsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$VirtualInventoryLotsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$VirtualInventoryLotsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$VirtualInventoryLotsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> dealId = const Value.absent(),
                Value<int> weightKg = const Value.absent(),
                Value<int> costBasisPaisa = const Value.absent(),
                Value<bool> isReleased = const Value.absent(),
                Value<DateTime?> releasedAt = const Value.absent(),
                Value<int?> cogsAmountPaisa = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => VirtualInventoryLotsCompanion(
                id: id,
                dealId: dealId,
                weightKg: weightKg,
                costBasisPaisa: costBasisPaisa,
                isReleased: isReleased,
                releasedAt: releasedAt,
                cogsAmountPaisa: cogsAmountPaisa,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String dealId,
                required int weightKg,
                required int costBasisPaisa,
                Value<bool> isReleased = const Value.absent(),
                Value<DateTime?> releasedAt = const Value.absent(),
                Value<int?> cogsAmountPaisa = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => VirtualInventoryLotsCompanion.insert(
                id: id,
                dealId: dealId,
                weightKg: weightKg,
                costBasisPaisa: costBasisPaisa,
                isReleased: isReleased,
                releasedAt: releasedAt,
                cogsAmountPaisa: cogsAmountPaisa,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$VirtualInventoryLotsTable, VirtualInventoryLot>(
                    table,
                  ),
                  $$VirtualInventoryLotsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({dealId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (dealId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.dealId,
                        referencedTable: $$VirtualInventoryLotsTableReferences
                            ._dealIdTable(db),
                        referencedColumn: $$VirtualInventoryLotsTableReferences
                            ._dealIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$VirtualInventoryLotsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $VirtualInventoryLotsTable,
      VirtualInventoryLot,
      $$VirtualInventoryLotsTableFilterComposer,
      $$VirtualInventoryLotsTableOrderingComposer,
      $$VirtualInventoryLotsTableAnnotationComposer,
      $$VirtualInventoryLotsTableCreateCompanionBuilder,
      $$VirtualInventoryLotsTableUpdateCompanionBuilder,
      (VirtualInventoryLot, $$VirtualInventoryLotsTableReferences),
      VirtualInventoryLot,
      PrefetchHooks Function({bool dealId})
    >;
typedef $$PaymentVouchersTableCreateCompanionBuilder =
    PaymentVouchersCompanion Function({
      required String id,
      required String operationId,
      required String dealerId,
      required String voucherType,
      required String accountId,
      Value<String?> destinationAccountId,
      Value<String?> partyId,
      Value<String?> dealId,
      required int amountPaisa,
      required String paymentDate,
      Value<String?> notes,
      Value<bool> isReversed,
      Value<String?> reversalOfId,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$PaymentVouchersTableUpdateCompanionBuilder =
    PaymentVouchersCompanion Function({
      Value<String> id,
      Value<String> operationId,
      Value<String> dealerId,
      Value<String> voucherType,
      Value<String> accountId,
      Value<String?> destinationAccountId,
      Value<String?> partyId,
      Value<String?> dealId,
      Value<int> amountPaisa,
      Value<String> paymentDate,
      Value<String?> notes,
      Value<bool> isReversed,
      Value<String?> reversalOfId,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

final class $$PaymentVouchersTableReferences
    extends
        BaseReferences<_$AppDatabase, $PaymentVouchersTable, PaymentVoucher> {
  $$PaymentVouchersTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $BankAccountsTable _accountIdTable(_$AppDatabase db) => db.bankAccounts
      .createAlias('payment_vouchers__account_id__bank_accounts__id');

  $$BankAccountsTableProcessedTableManager get accountId {
    final $_column = $_itemColumn<String>('account_id')!;

    final manager = $$BankAccountsTableTableManager(
      $_db,
      $_db.bankAccounts,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_accountIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $BankAccountsTable _destinationAccountIdTable(_$AppDatabase db) =>
      db.bankAccounts.createAlias(
        'payment_vouchers__destination_account_id__bank_accounts__id',
      );

  $$BankAccountsTableProcessedTableManager? get destinationAccountId {
    final $_column = $_itemColumn<String>('destination_account_id');
    if ($_column == null) return null;
    final manager = $$BankAccountsTableTableManager(
      $_db,
      $_db.bankAccounts,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(
      _destinationAccountIdTable($_db),
    );
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $PartiesTable _partyIdTable(_$AppDatabase db) =>
      db.parties.createAlias('payment_vouchers__party_id__parties__id');

  $$PartiesTableProcessedTableManager? get partyId {
    final $_column = $_itemColumn<String>('party_id');
    if ($_column == null) return null;
    final manager = $$PartiesTableTableManager(
      $_db,
      $_db.parties,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_partyIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $DealsTable _dealIdTable(_$AppDatabase db) =>
      db.deals.createAlias('payment_vouchers__deal_id__deals__id');

  $$DealsTableProcessedTableManager? get dealId {
    final $_column = $_itemColumn<String>('deal_id');
    if ($_column == null) return null;
    final manager = $$DealsTableTableManager(
      $_db,
      $_db.deals,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_dealIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$PaymentVouchersTableFilterComposer
    extends Composer<_$AppDatabase, $PaymentVouchersTable> {
  $$PaymentVouchersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dealerId => $composableBuilder(
    column: $table.dealerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get voucherType => $composableBuilder(
    column: $table.voucherType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get amountPaisa => $composableBuilder(
    column: $table.amountPaisa,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get paymentDate => $composableBuilder(
    column: $table.paymentDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isReversed => $composableBuilder(
    column: $table.isReversed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reversalOfId => $composableBuilder(
    column: $table.reversalOfId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  $$BankAccountsTableFilterComposer get accountId {
    final $$BankAccountsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.bankAccounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BankAccountsTableFilterComposer(
            $db: $db,
            $table: $db.bankAccounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$BankAccountsTableFilterComposer get destinationAccountId {
    final $$BankAccountsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.destinationAccountId,
      referencedTable: $db.bankAccounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BankAccountsTableFilterComposer(
            $db: $db,
            $table: $db.bankAccounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$PartiesTableFilterComposer get partyId {
    final $$PartiesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.partyId,
      referencedTable: $db.parties,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PartiesTableFilterComposer(
            $db: $db,
            $table: $db.parties,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$DealsTableFilterComposer get dealId {
    final $$DealsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.dealId,
      referencedTable: $db.deals,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DealsTableFilterComposer(
            $db: $db,
            $table: $db.deals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PaymentVouchersTableOrderingComposer
    extends Composer<_$AppDatabase, $PaymentVouchersTable> {
  $$PaymentVouchersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dealerId => $composableBuilder(
    column: $table.dealerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get voucherType => $composableBuilder(
    column: $table.voucherType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get amountPaisa => $composableBuilder(
    column: $table.amountPaisa,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get paymentDate => $composableBuilder(
    column: $table.paymentDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isReversed => $composableBuilder(
    column: $table.isReversed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reversalOfId => $composableBuilder(
    column: $table.reversalOfId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$BankAccountsTableOrderingComposer get accountId {
    final $$BankAccountsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.bankAccounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BankAccountsTableOrderingComposer(
            $db: $db,
            $table: $db.bankAccounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$BankAccountsTableOrderingComposer get destinationAccountId {
    final $$BankAccountsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.destinationAccountId,
      referencedTable: $db.bankAccounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BankAccountsTableOrderingComposer(
            $db: $db,
            $table: $db.bankAccounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$PartiesTableOrderingComposer get partyId {
    final $$PartiesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.partyId,
      referencedTable: $db.parties,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PartiesTableOrderingComposer(
            $db: $db,
            $table: $db.parties,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$DealsTableOrderingComposer get dealId {
    final $$DealsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.dealId,
      referencedTable: $db.deals,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DealsTableOrderingComposer(
            $db: $db,
            $table: $db.deals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PaymentVouchersTableAnnotationComposer
    extends Composer<_$AppDatabase, $PaymentVouchersTable> {
  $$PaymentVouchersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get dealerId =>
      $composableBuilder(column: $table.dealerId, builder: (column) => column);

  GeneratedColumn<String> get voucherType => $composableBuilder(
    column: $table.voucherType,
    builder: (column) => column,
  );

  GeneratedColumn<int> get amountPaisa => $composableBuilder(
    column: $table.amountPaisa,
    builder: (column) => column,
  );

  GeneratedColumn<String> get paymentDate => $composableBuilder(
    column: $table.paymentDate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<bool> get isReversed => $composableBuilder(
    column: $table.isReversed,
    builder: (column) => column,
  );

  GeneratedColumn<String> get reversalOfId => $composableBuilder(
    column: $table.reversalOfId,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$BankAccountsTableAnnotationComposer get accountId {
    final $$BankAccountsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.bankAccounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BankAccountsTableAnnotationComposer(
            $db: $db,
            $table: $db.bankAccounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$BankAccountsTableAnnotationComposer get destinationAccountId {
    final $$BankAccountsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.destinationAccountId,
      referencedTable: $db.bankAccounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BankAccountsTableAnnotationComposer(
            $db: $db,
            $table: $db.bankAccounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$PartiesTableAnnotationComposer get partyId {
    final $$PartiesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.partyId,
      referencedTable: $db.parties,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PartiesTableAnnotationComposer(
            $db: $db,
            $table: $db.parties,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$DealsTableAnnotationComposer get dealId {
    final $$DealsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.dealId,
      referencedTable: $db.deals,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DealsTableAnnotationComposer(
            $db: $db,
            $table: $db.deals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PaymentVouchersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PaymentVouchersTable,
          PaymentVoucher,
          $$PaymentVouchersTableFilterComposer,
          $$PaymentVouchersTableOrderingComposer,
          $$PaymentVouchersTableAnnotationComposer,
          $$PaymentVouchersTableCreateCompanionBuilder,
          $$PaymentVouchersTableUpdateCompanionBuilder,
          (PaymentVoucher, $$PaymentVouchersTableReferences),
          PaymentVoucher,
          PrefetchHooks Function({
            bool accountId,
            bool destinationAccountId,
            bool partyId,
            bool dealId,
          })
        > {
  $$PaymentVouchersTableTableManager(
    _$AppDatabase db,
    $PaymentVouchersTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PaymentVouchersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PaymentVouchersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PaymentVouchersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> operationId = const Value.absent(),
                Value<String> dealerId = const Value.absent(),
                Value<String> voucherType = const Value.absent(),
                Value<String> accountId = const Value.absent(),
                Value<String?> destinationAccountId = const Value.absent(),
                Value<String?> partyId = const Value.absent(),
                Value<String?> dealId = const Value.absent(),
                Value<int> amountPaisa = const Value.absent(),
                Value<String> paymentDate = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<bool> isReversed = const Value.absent(),
                Value<String?> reversalOfId = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PaymentVouchersCompanion(
                id: id,
                operationId: operationId,
                dealerId: dealerId,
                voucherType: voucherType,
                accountId: accountId,
                destinationAccountId: destinationAccountId,
                partyId: partyId,
                dealId: dealId,
                amountPaisa: amountPaisa,
                paymentDate: paymentDate,
                notes: notes,
                isReversed: isReversed,
                reversalOfId: reversalOfId,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String operationId,
                required String dealerId,
                required String voucherType,
                required String accountId,
                Value<String?> destinationAccountId = const Value.absent(),
                Value<String?> partyId = const Value.absent(),
                Value<String?> dealId = const Value.absent(),
                required int amountPaisa,
                required String paymentDate,
                Value<String?> notes = const Value.absent(),
                Value<bool> isReversed = const Value.absent(),
                Value<String?> reversalOfId = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => PaymentVouchersCompanion.insert(
                id: id,
                operationId: operationId,
                dealerId: dealerId,
                voucherType: voucherType,
                accountId: accountId,
                destinationAccountId: destinationAccountId,
                partyId: partyId,
                dealId: dealId,
                amountPaisa: amountPaisa,
                paymentDate: paymentDate,
                notes: notes,
                isReversed: isReversed,
                reversalOfId: reversalOfId,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PaymentVouchersTable, PaymentVoucher>(table),
                  $$PaymentVouchersTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                accountId = false,
                destinationAccountId = false,
                partyId = false,
                dealId = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (accountId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.accountId,
                            referencedTable: $$PaymentVouchersTableReferences
                                ._accountIdTable(db),
                            referencedColumn: $$PaymentVouchersTableReferences
                                ._accountIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (destinationAccountId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.destinationAccountId,
                            referencedTable: $$PaymentVouchersTableReferences
                                ._destinationAccountIdTable(db),
                            referencedColumn: $$PaymentVouchersTableReferences
                                ._destinationAccountIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (partyId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.partyId,
                            referencedTable: $$PaymentVouchersTableReferences
                                ._partyIdTable(db),
                            referencedColumn: $$PaymentVouchersTableReferences
                                ._partyIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (dealId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.dealId,
                            referencedTable: $$PaymentVouchersTableReferences
                                ._dealIdTable(db),
                            referencedColumn: $$PaymentVouchersTableReferences
                                ._dealIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [];
                  },
                );
              },
        ),
      );
}

typedef $$PaymentVouchersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PaymentVouchersTable,
      PaymentVoucher,
      $$PaymentVouchersTableFilterComposer,
      $$PaymentVouchersTableOrderingComposer,
      $$PaymentVouchersTableAnnotationComposer,
      $$PaymentVouchersTableCreateCompanionBuilder,
      $$PaymentVouchersTableUpdateCompanionBuilder,
      (PaymentVoucher, $$PaymentVouchersTableReferences),
      PaymentVoucher,
      PrefetchHooks Function({
        bool accountId,
        bool destinationAccountId,
        bool partyId,
        bool dealId,
      })
    >;
typedef $$ExpenseVouchersTableCreateCompanionBuilder =
    ExpenseVouchersCompanion Function({
      required String id,
      required String operationId,
      required String dealerId,
      Value<String?> accountId,
      Value<String> settlementMode,
      Value<String?> payeePartyId,
      required int totalAmountPaisa,
      required String expenseDate,
      Value<String?> description,
      Value<bool> isReversed,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$ExpenseVouchersTableUpdateCompanionBuilder =
    ExpenseVouchersCompanion Function({
      Value<String> id,
      Value<String> operationId,
      Value<String> dealerId,
      Value<String?> accountId,
      Value<String> settlementMode,
      Value<String?> payeePartyId,
      Value<int> totalAmountPaisa,
      Value<String> expenseDate,
      Value<String?> description,
      Value<bool> isReversed,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

final class $$ExpenseVouchersTableReferences
    extends
        BaseReferences<_$AppDatabase, $ExpenseVouchersTable, ExpenseVoucher> {
  $$ExpenseVouchersTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $BankAccountsTable _accountIdTable(_$AppDatabase db) => db.bankAccounts
      .createAlias('expense_vouchers__account_id__bank_accounts__id');

  $$BankAccountsTableProcessedTableManager? get accountId {
    final $_column = $_itemColumn<String>('account_id');
    if ($_column == null) return null;
    final manager = $$BankAccountsTableTableManager(
      $_db,
      $_db.bankAccounts,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_accountIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $PartiesTable _payeePartyIdTable(_$AppDatabase db) =>
      db.parties.createAlias('expense_vouchers__payee_party_id__parties__id');

  $$PartiesTableProcessedTableManager? get payeePartyId {
    final $_column = $_itemColumn<String>('payee_party_id');
    if ($_column == null) return null;
    final manager = $$PartiesTableTableManager(
      $_db,
      $_db.parties,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_payeePartyIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$ExpenseLinesTable, List<ExpenseLine>>
  _expenseLinesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.expenseLines,
    aliasName: 'expense_vouchers__id__expense_lines__expense_voucher_id',
  );

  $$ExpenseLinesTableProcessedTableManager get expenseLinesRefs {
    final manager = $$ExpenseLinesTableTableManager($_db, $_db.expenseLines)
        .filter(
          (f) => f.expenseVoucherId.id.sqlEquals($_itemColumn<String>('id')!),
        );

    final cache = $_typedResult.readTableOrNull(_expenseLinesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ExpenseVouchersTableFilterComposer
    extends Composer<_$AppDatabase, $ExpenseVouchersTable> {
  $$ExpenseVouchersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dealerId => $composableBuilder(
    column: $table.dealerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get settlementMode => $composableBuilder(
    column: $table.settlementMode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get totalAmountPaisa => $composableBuilder(
    column: $table.totalAmountPaisa,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get expenseDate => $composableBuilder(
    column: $table.expenseDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isReversed => $composableBuilder(
    column: $table.isReversed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  $$BankAccountsTableFilterComposer get accountId {
    final $$BankAccountsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.bankAccounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BankAccountsTableFilterComposer(
            $db: $db,
            $table: $db.bankAccounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$PartiesTableFilterComposer get payeePartyId {
    final $$PartiesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.payeePartyId,
      referencedTable: $db.parties,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PartiesTableFilterComposer(
            $db: $db,
            $table: $db.parties,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> expenseLinesRefs(
    Expression<bool> Function($$ExpenseLinesTableFilterComposer f) f,
  ) {
    final $$ExpenseLinesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.expenseLines,
      getReferencedColumn: (t) => t.expenseVoucherId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExpenseLinesTableFilterComposer(
            $db: $db,
            $table: $db.expenseLines,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ExpenseVouchersTableOrderingComposer
    extends Composer<_$AppDatabase, $ExpenseVouchersTable> {
  $$ExpenseVouchersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dealerId => $composableBuilder(
    column: $table.dealerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get settlementMode => $composableBuilder(
    column: $table.settlementMode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get totalAmountPaisa => $composableBuilder(
    column: $table.totalAmountPaisa,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get expenseDate => $composableBuilder(
    column: $table.expenseDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isReversed => $composableBuilder(
    column: $table.isReversed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$BankAccountsTableOrderingComposer get accountId {
    final $$BankAccountsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.bankAccounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BankAccountsTableOrderingComposer(
            $db: $db,
            $table: $db.bankAccounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$PartiesTableOrderingComposer get payeePartyId {
    final $$PartiesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.payeePartyId,
      referencedTable: $db.parties,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PartiesTableOrderingComposer(
            $db: $db,
            $table: $db.parties,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ExpenseVouchersTableAnnotationComposer
    extends Composer<_$AppDatabase, $ExpenseVouchersTable> {
  $$ExpenseVouchersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get dealerId =>
      $composableBuilder(column: $table.dealerId, builder: (column) => column);

  GeneratedColumn<String> get settlementMode => $composableBuilder(
    column: $table.settlementMode,
    builder: (column) => column,
  );

  GeneratedColumn<int> get totalAmountPaisa => $composableBuilder(
    column: $table.totalAmountPaisa,
    builder: (column) => column,
  );

  GeneratedColumn<String> get expenseDate => $composableBuilder(
    column: $table.expenseDate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isReversed => $composableBuilder(
    column: $table.isReversed,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$BankAccountsTableAnnotationComposer get accountId {
    final $$BankAccountsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.bankAccounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BankAccountsTableAnnotationComposer(
            $db: $db,
            $table: $db.bankAccounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$PartiesTableAnnotationComposer get payeePartyId {
    final $$PartiesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.payeePartyId,
      referencedTable: $db.parties,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PartiesTableAnnotationComposer(
            $db: $db,
            $table: $db.parties,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> expenseLinesRefs<T extends Object>(
    Expression<T> Function($$ExpenseLinesTableAnnotationComposer a) f,
  ) {
    final $$ExpenseLinesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.expenseLines,
      getReferencedColumn: (t) => t.expenseVoucherId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExpenseLinesTableAnnotationComposer(
            $db: $db,
            $table: $db.expenseLines,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ExpenseVouchersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ExpenseVouchersTable,
          ExpenseVoucher,
          $$ExpenseVouchersTableFilterComposer,
          $$ExpenseVouchersTableOrderingComposer,
          $$ExpenseVouchersTableAnnotationComposer,
          $$ExpenseVouchersTableCreateCompanionBuilder,
          $$ExpenseVouchersTableUpdateCompanionBuilder,
          (ExpenseVoucher, $$ExpenseVouchersTableReferences),
          ExpenseVoucher,
          PrefetchHooks Function({
            bool accountId,
            bool payeePartyId,
            bool expenseLinesRefs,
          })
        > {
  $$ExpenseVouchersTableTableManager(
    _$AppDatabase db,
    $ExpenseVouchersTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ExpenseVouchersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ExpenseVouchersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ExpenseVouchersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> operationId = const Value.absent(),
                Value<String> dealerId = const Value.absent(),
                Value<String?> accountId = const Value.absent(),
                Value<String> settlementMode = const Value.absent(),
                Value<String?> payeePartyId = const Value.absent(),
                Value<int> totalAmountPaisa = const Value.absent(),
                Value<String> expenseDate = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<bool> isReversed = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ExpenseVouchersCompanion(
                id: id,
                operationId: operationId,
                dealerId: dealerId,
                accountId: accountId,
                settlementMode: settlementMode,
                payeePartyId: payeePartyId,
                totalAmountPaisa: totalAmountPaisa,
                expenseDate: expenseDate,
                description: description,
                isReversed: isReversed,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String operationId,
                required String dealerId,
                Value<String?> accountId = const Value.absent(),
                Value<String> settlementMode = const Value.absent(),
                Value<String?> payeePartyId = const Value.absent(),
                required int totalAmountPaisa,
                required String expenseDate,
                Value<String?> description = const Value.absent(),
                Value<bool> isReversed = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => ExpenseVouchersCompanion.insert(
                id: id,
                operationId: operationId,
                dealerId: dealerId,
                accountId: accountId,
                settlementMode: settlementMode,
                payeePartyId: payeePartyId,
                totalAmountPaisa: totalAmountPaisa,
                expenseDate: expenseDate,
                description: description,
                isReversed: isReversed,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ExpenseVouchersTable, ExpenseVoucher>(table),
                  $$ExpenseVouchersTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                accountId = false,
                payeePartyId = false,
                expenseLinesRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (expenseLinesRefs) db.expenseLines,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (accountId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.accountId,
                            referencedTable: $$ExpenseVouchersTableReferences
                                ._accountIdTable(db),
                            referencedColumn: $$ExpenseVouchersTableReferences
                                ._accountIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (payeePartyId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.payeePartyId,
                            referencedTable: $$ExpenseVouchersTableReferences
                                ._payeePartyIdTable(db),
                            referencedColumn: $$ExpenseVouchersTableReferences
                                ._payeePartyIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (expenseLinesRefs)
                        await $_getPrefetchedDataByColumns<
                          ExpenseVoucher,
                          $ExpenseVouchersTable,
                          ExpenseLine,
                          $ExpenseLinesTable
                        >(
                          currentTable: table,
                          referencedTable: $$ExpenseVouchersTableReferences
                              ._expenseLinesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ExpenseVouchersTableReferences(
                                db,
                                table,
                                p0,
                              ).expenseLinesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'expense_voucher_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$ExpenseVouchersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ExpenseVouchersTable,
      ExpenseVoucher,
      $$ExpenseVouchersTableFilterComposer,
      $$ExpenseVouchersTableOrderingComposer,
      $$ExpenseVouchersTableAnnotationComposer,
      $$ExpenseVouchersTableCreateCompanionBuilder,
      $$ExpenseVouchersTableUpdateCompanionBuilder,
      (ExpenseVoucher, $$ExpenseVouchersTableReferences),
      ExpenseVoucher,
      PrefetchHooks Function({
        bool accountId,
        bool payeePartyId,
        bool expenseLinesRefs,
      })
    >;
typedef $$ExpenseLinesTableCreateCompanionBuilder =
    ExpenseLinesCompanion Function({
      required String id,
      required String expenseVoucherId,
      required String category,
      Value<String?> dealId,
      required int amountPaisa,
      Value<String?> notes,
      Value<int> rowid,
    });
typedef $$ExpenseLinesTableUpdateCompanionBuilder =
    ExpenseLinesCompanion Function({
      Value<String> id,
      Value<String> expenseVoucherId,
      Value<String> category,
      Value<String?> dealId,
      Value<int> amountPaisa,
      Value<String?> notes,
      Value<int> rowid,
    });

final class $$ExpenseLinesTableReferences
    extends BaseReferences<_$AppDatabase, $ExpenseLinesTable, ExpenseLine> {
  $$ExpenseLinesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ExpenseVouchersTable _expenseVoucherIdTable(_$AppDatabase db) => db
      .expenseVouchers
      .createAlias('expense_lines__expense_voucher_id__expense_vouchers__id');

  $$ExpenseVouchersTableProcessedTableManager get expenseVoucherId {
    final $_column = $_itemColumn<String>('expense_voucher_id')!;

    final manager = $$ExpenseVouchersTableTableManager(
      $_db,
      $_db.expenseVouchers,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_expenseVoucherIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $DealsTable _dealIdTable(_$AppDatabase db) =>
      db.deals.createAlias('expense_lines__deal_id__deals__id');

  $$DealsTableProcessedTableManager? get dealId {
    final $_column = $_itemColumn<String>('deal_id');
    if ($_column == null) return null;
    final manager = $$DealsTableTableManager(
      $_db,
      $_db.deals,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_dealIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ExpenseLinesTableFilterComposer
    extends Composer<_$AppDatabase, $ExpenseLinesTable> {
  $$ExpenseLinesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get amountPaisa => $composableBuilder(
    column: $table.amountPaisa,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  $$ExpenseVouchersTableFilterComposer get expenseVoucherId {
    final $$ExpenseVouchersTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.expenseVoucherId,
      referencedTable: $db.expenseVouchers,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExpenseVouchersTableFilterComposer(
            $db: $db,
            $table: $db.expenseVouchers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$DealsTableFilterComposer get dealId {
    final $$DealsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.dealId,
      referencedTable: $db.deals,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DealsTableFilterComposer(
            $db: $db,
            $table: $db.deals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ExpenseLinesTableOrderingComposer
    extends Composer<_$AppDatabase, $ExpenseLinesTable> {
  $$ExpenseLinesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get amountPaisa => $composableBuilder(
    column: $table.amountPaisa,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  $$ExpenseVouchersTableOrderingComposer get expenseVoucherId {
    final $$ExpenseVouchersTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.expenseVoucherId,
      referencedTable: $db.expenseVouchers,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExpenseVouchersTableOrderingComposer(
            $db: $db,
            $table: $db.expenseVouchers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$DealsTableOrderingComposer get dealId {
    final $$DealsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.dealId,
      referencedTable: $db.deals,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DealsTableOrderingComposer(
            $db: $db,
            $table: $db.deals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ExpenseLinesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ExpenseLinesTable> {
  $$ExpenseLinesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<int> get amountPaisa => $composableBuilder(
    column: $table.amountPaisa,
    builder: (column) => column,
  );

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  $$ExpenseVouchersTableAnnotationComposer get expenseVoucherId {
    final $$ExpenseVouchersTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.expenseVoucherId,
      referencedTable: $db.expenseVouchers,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExpenseVouchersTableAnnotationComposer(
            $db: $db,
            $table: $db.expenseVouchers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$DealsTableAnnotationComposer get dealId {
    final $$DealsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.dealId,
      referencedTable: $db.deals,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DealsTableAnnotationComposer(
            $db: $db,
            $table: $db.deals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ExpenseLinesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ExpenseLinesTable,
          ExpenseLine,
          $$ExpenseLinesTableFilterComposer,
          $$ExpenseLinesTableOrderingComposer,
          $$ExpenseLinesTableAnnotationComposer,
          $$ExpenseLinesTableCreateCompanionBuilder,
          $$ExpenseLinesTableUpdateCompanionBuilder,
          (ExpenseLine, $$ExpenseLinesTableReferences),
          ExpenseLine,
          PrefetchHooks Function({bool expenseVoucherId, bool dealId})
        > {
  $$ExpenseLinesTableTableManager(_$AppDatabase db, $ExpenseLinesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ExpenseLinesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ExpenseLinesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ExpenseLinesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> expenseVoucherId = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<String?> dealId = const Value.absent(),
                Value<int> amountPaisa = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ExpenseLinesCompanion(
                id: id,
                expenseVoucherId: expenseVoucherId,
                category: category,
                dealId: dealId,
                amountPaisa: amountPaisa,
                notes: notes,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String expenseVoucherId,
                required String category,
                Value<String?> dealId = const Value.absent(),
                required int amountPaisa,
                Value<String?> notes = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ExpenseLinesCompanion.insert(
                id: id,
                expenseVoucherId: expenseVoucherId,
                category: category,
                dealId: dealId,
                amountPaisa: amountPaisa,
                notes: notes,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ExpenseLinesTable, ExpenseLine>(table),
                  $$ExpenseLinesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({expenseVoucherId = false, dealId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (expenseVoucherId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.expenseVoucherId,
                        referencedTable: $$ExpenseLinesTableReferences
                            ._expenseVoucherIdTable(db),
                        referencedColumn: $$ExpenseLinesTableReferences
                            ._expenseVoucherIdTable(db)
                            .id,
                      ) as T;
                    }
                    if (dealId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.dealId,
                        referencedTable: $$ExpenseLinesTableReferences
                            ._dealIdTable(db),
                        referencedColumn: $$ExpenseLinesTableReferences
                            ._dealIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ExpenseLinesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ExpenseLinesTable,
      ExpenseLine,
      $$ExpenseLinesTableFilterComposer,
      $$ExpenseLinesTableOrderingComposer,
      $$ExpenseLinesTableAnnotationComposer,
      $$ExpenseLinesTableCreateCompanionBuilder,
      $$ExpenseLinesTableUpdateCompanionBuilder,
      (ExpenseLine, $$ExpenseLinesTableReferences),
      ExpenseLine,
      PrefetchHooks Function({bool expenseVoucherId, bool dealId})
    >;
typedef $$OwnerDrawingsTableCreateCompanionBuilder =
    OwnerDrawingsCompanion Function({
      required String id,
      required String operationId,
      required String dealerId,
      required String accountId,
      required int amountPaisa,
      required String drawingDate,
      Value<String?> notes,
      Value<bool> isReversed,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$OwnerDrawingsTableUpdateCompanionBuilder =
    OwnerDrawingsCompanion Function({
      Value<String> id,
      Value<String> operationId,
      Value<String> dealerId,
      Value<String> accountId,
      Value<int> amountPaisa,
      Value<String> drawingDate,
      Value<String?> notes,
      Value<bool> isReversed,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

final class $$OwnerDrawingsTableReferences
    extends BaseReferences<_$AppDatabase, $OwnerDrawingsTable, OwnerDrawing> {
  $$OwnerDrawingsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $BankAccountsTable _accountIdTable(_$AppDatabase db) => db.bankAccounts
      .createAlias('owner_drawings__account_id__bank_accounts__id');

  $$BankAccountsTableProcessedTableManager get accountId {
    final $_column = $_itemColumn<String>('account_id')!;

    final manager = $$BankAccountsTableTableManager(
      $_db,
      $_db.bankAccounts,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_accountIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$OwnerDrawingsTableFilterComposer
    extends Composer<_$AppDatabase, $OwnerDrawingsTable> {
  $$OwnerDrawingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dealerId => $composableBuilder(
    column: $table.dealerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get amountPaisa => $composableBuilder(
    column: $table.amountPaisa,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get drawingDate => $composableBuilder(
    column: $table.drawingDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isReversed => $composableBuilder(
    column: $table.isReversed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  $$BankAccountsTableFilterComposer get accountId {
    final $$BankAccountsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.bankAccounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BankAccountsTableFilterComposer(
            $db: $db,
            $table: $db.bankAccounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$OwnerDrawingsTableOrderingComposer
    extends Composer<_$AppDatabase, $OwnerDrawingsTable> {
  $$OwnerDrawingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dealerId => $composableBuilder(
    column: $table.dealerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get amountPaisa => $composableBuilder(
    column: $table.amountPaisa,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get drawingDate => $composableBuilder(
    column: $table.drawingDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isReversed => $composableBuilder(
    column: $table.isReversed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$BankAccountsTableOrderingComposer get accountId {
    final $$BankAccountsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.bankAccounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BankAccountsTableOrderingComposer(
            $db: $db,
            $table: $db.bankAccounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$OwnerDrawingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $OwnerDrawingsTable> {
  $$OwnerDrawingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get dealerId =>
      $composableBuilder(column: $table.dealerId, builder: (column) => column);

  GeneratedColumn<int> get amountPaisa => $composableBuilder(
    column: $table.amountPaisa,
    builder: (column) => column,
  );

  GeneratedColumn<String> get drawingDate => $composableBuilder(
    column: $table.drawingDate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<bool> get isReversed => $composableBuilder(
    column: $table.isReversed,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$BankAccountsTableAnnotationComposer get accountId {
    final $$BankAccountsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.bankAccounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BankAccountsTableAnnotationComposer(
            $db: $db,
            $table: $db.bankAccounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$OwnerDrawingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $OwnerDrawingsTable,
          OwnerDrawing,
          $$OwnerDrawingsTableFilterComposer,
          $$OwnerDrawingsTableOrderingComposer,
          $$OwnerDrawingsTableAnnotationComposer,
          $$OwnerDrawingsTableCreateCompanionBuilder,
          $$OwnerDrawingsTableUpdateCompanionBuilder,
          (OwnerDrawing, $$OwnerDrawingsTableReferences),
          OwnerDrawing,
          PrefetchHooks Function({bool accountId})
        > {
  $$OwnerDrawingsTableTableManager(_$AppDatabase db, $OwnerDrawingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OwnerDrawingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OwnerDrawingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OwnerDrawingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> operationId = const Value.absent(),
                Value<String> dealerId = const Value.absent(),
                Value<String> accountId = const Value.absent(),
                Value<int> amountPaisa = const Value.absent(),
                Value<String> drawingDate = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<bool> isReversed = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => OwnerDrawingsCompanion(
                id: id,
                operationId: operationId,
                dealerId: dealerId,
                accountId: accountId,
                amountPaisa: amountPaisa,
                drawingDate: drawingDate,
                notes: notes,
                isReversed: isReversed,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String operationId,
                required String dealerId,
                required String accountId,
                required int amountPaisa,
                required String drawingDate,
                Value<String?> notes = const Value.absent(),
                Value<bool> isReversed = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => OwnerDrawingsCompanion.insert(
                id: id,
                operationId: operationId,
                dealerId: dealerId,
                accountId: accountId,
                amountPaisa: amountPaisa,
                drawingDate: drawingDate,
                notes: notes,
                isReversed: isReversed,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$OwnerDrawingsTable, OwnerDrawing>(table),
                  $$OwnerDrawingsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({accountId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (accountId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.accountId,
                        referencedTable: $$OwnerDrawingsTableReferences
                            ._accountIdTable(db),
                        referencedColumn: $$OwnerDrawingsTableReferences
                            ._accountIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$OwnerDrawingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $OwnerDrawingsTable,
      OwnerDrawing,
      $$OwnerDrawingsTableFilterComposer,
      $$OwnerDrawingsTableOrderingComposer,
      $$OwnerDrawingsTableAnnotationComposer,
      $$OwnerDrawingsTableCreateCompanionBuilder,
      $$OwnerDrawingsTableUpdateCompanionBuilder,
      (OwnerDrawing, $$OwnerDrawingsTableReferences),
      OwnerDrawing,
      PrefetchHooks Function({bool accountId})
    >;
typedef $$JournalEntriesTableCreateCompanionBuilder =
    JournalEntriesCompanion Function({
      required String id,
      required String operationId,
      required String accountingDate,
      Value<String?> memo,
      Value<String?> reversalOfEntryId,
      Value<bool> isReversed,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$JournalEntriesTableUpdateCompanionBuilder =
    JournalEntriesCompanion Function({
      Value<String> id,
      Value<String> operationId,
      Value<String> accountingDate,
      Value<String?> memo,
      Value<String?> reversalOfEntryId,
      Value<bool> isReversed,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

final class $$JournalEntriesTableReferences
    extends BaseReferences<_$AppDatabase, $JournalEntriesTable, JournalEntry> {
  $$JournalEntriesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static MultiTypedResultKey<$JournalLinesTable, List<JournalLine>>
  _journalLinesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.journalLines,
    aliasName: 'journal_entries__id__journal_lines__entry_id',
  );

  $$JournalLinesTableProcessedTableManager get journalLinesRefs {
    final manager = $$JournalLinesTableTableManager(
      $_db,
      $_db.journalLines,
    ).filter((f) => f.entryId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_journalLinesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$JournalEntriesTableFilterComposer
    extends Composer<_$AppDatabase, $JournalEntriesTable> {
  $$JournalEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get accountingDate => $composableBuilder(
    column: $table.accountingDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get memo => $composableBuilder(
    column: $table.memo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reversalOfEntryId => $composableBuilder(
    column: $table.reversalOfEntryId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isReversed => $composableBuilder(
    column: $table.isReversed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> journalLinesRefs(
    Expression<bool> Function($$JournalLinesTableFilterComposer f) f,
  ) {
    final $$JournalLinesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.journalLines,
      getReferencedColumn: (t) => t.entryId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$JournalLinesTableFilterComposer(
            $db: $db,
            $table: $db.journalLines,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$JournalEntriesTableOrderingComposer
    extends Composer<_$AppDatabase, $JournalEntriesTable> {
  $$JournalEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get accountingDate => $composableBuilder(
    column: $table.accountingDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get memo => $composableBuilder(
    column: $table.memo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reversalOfEntryId => $composableBuilder(
    column: $table.reversalOfEntryId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isReversed => $composableBuilder(
    column: $table.isReversed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$JournalEntriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $JournalEntriesTable> {
  $$JournalEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get accountingDate => $composableBuilder(
    column: $table.accountingDate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get memo =>
      $composableBuilder(column: $table.memo, builder: (column) => column);

  GeneratedColumn<String> get reversalOfEntryId => $composableBuilder(
    column: $table.reversalOfEntryId,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isReversed => $composableBuilder(
    column: $table.isReversed,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  Expression<T> journalLinesRefs<T extends Object>(
    Expression<T> Function($$JournalLinesTableAnnotationComposer a) f,
  ) {
    final $$JournalLinesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.journalLines,
      getReferencedColumn: (t) => t.entryId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$JournalLinesTableAnnotationComposer(
            $db: $db,
            $table: $db.journalLines,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$JournalEntriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $JournalEntriesTable,
          JournalEntry,
          $$JournalEntriesTableFilterComposer,
          $$JournalEntriesTableOrderingComposer,
          $$JournalEntriesTableAnnotationComposer,
          $$JournalEntriesTableCreateCompanionBuilder,
          $$JournalEntriesTableUpdateCompanionBuilder,
          (JournalEntry, $$JournalEntriesTableReferences),
          JournalEntry,
          PrefetchHooks Function({bool journalLinesRefs})
        > {
  $$JournalEntriesTableTableManager(
    _$AppDatabase db,
    $JournalEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$JournalEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$JournalEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$JournalEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> operationId = const Value.absent(),
                Value<String> accountingDate = const Value.absent(),
                Value<String?> memo = const Value.absent(),
                Value<String?> reversalOfEntryId = const Value.absent(),
                Value<bool> isReversed = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => JournalEntriesCompanion(
                id: id,
                operationId: operationId,
                accountingDate: accountingDate,
                memo: memo,
                reversalOfEntryId: reversalOfEntryId,
                isReversed: isReversed,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String operationId,
                required String accountingDate,
                Value<String?> memo = const Value.absent(),
                Value<String?> reversalOfEntryId = const Value.absent(),
                Value<bool> isReversed = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => JournalEntriesCompanion.insert(
                id: id,
                operationId: operationId,
                accountingDate: accountingDate,
                memo: memo,
                reversalOfEntryId: reversalOfEntryId,
                isReversed: isReversed,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$JournalEntriesTable, JournalEntry>(table),
                  $$JournalEntriesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({journalLinesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (journalLinesRefs) db.journalLines],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (journalLinesRefs)
                    await $_getPrefetchedDataByColumns<
                      JournalEntry,
                      $JournalEntriesTable,
                      JournalLine,
                      $JournalLinesTable
                    >(
                      currentTable: table,
                      referencedTable: $$JournalEntriesTableReferences
                          ._journalLinesRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$JournalEntriesTableReferences(
                            db,
                            table,
                            p0,
                          ).journalLinesRefs,
                      currentColumn: 'id',
                      referencedColumn: 'entry_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$JournalEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $JournalEntriesTable,
      JournalEntry,
      $$JournalEntriesTableFilterComposer,
      $$JournalEntriesTableOrderingComposer,
      $$JournalEntriesTableAnnotationComposer,
      $$JournalEntriesTableCreateCompanionBuilder,
      $$JournalEntriesTableUpdateCompanionBuilder,
      (JournalEntry, $$JournalEntriesTableReferences),
      JournalEntry,
      PrefetchHooks Function({bool journalLinesRefs})
    >;
typedef $$JournalLinesTableCreateCompanionBuilder =
    JournalLinesCompanion Function({
      required String id,
      required String entryId,
      Value<String?> accountId,
      Value<String?> partyId,
      required String accountType,
      Value<int> debitPaisa,
      Value<int> creditPaisa,
      Value<String?> memo,
      Value<int> rowid,
    });
typedef $$JournalLinesTableUpdateCompanionBuilder =
    JournalLinesCompanion Function({
      Value<String> id,
      Value<String> entryId,
      Value<String?> accountId,
      Value<String?> partyId,
      Value<String> accountType,
      Value<int> debitPaisa,
      Value<int> creditPaisa,
      Value<String?> memo,
      Value<int> rowid,
    });

final class $$JournalLinesTableReferences
    extends BaseReferences<_$AppDatabase, $JournalLinesTable, JournalLine> {
  $$JournalLinesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $JournalEntriesTable _entryIdTable(_$AppDatabase db) => db
      .journalEntries
      .createAlias('journal_lines__entry_id__journal_entries__id');

  $$JournalEntriesTableProcessedTableManager get entryId {
    final $_column = $_itemColumn<String>('entry_id')!;

    final manager = $$JournalEntriesTableTableManager(
      $_db,
      $_db.journalEntries,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_entryIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $BankAccountsTable _accountIdTable(_$AppDatabase db) => db.bankAccounts
      .createAlias('journal_lines__account_id__bank_accounts__id');

  $$BankAccountsTableProcessedTableManager? get accountId {
    final $_column = $_itemColumn<String>('account_id');
    if ($_column == null) return null;
    final manager = $$BankAccountsTableTableManager(
      $_db,
      $_db.bankAccounts,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_accountIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $PartiesTable _partyIdTable(_$AppDatabase db) =>
      db.parties.createAlias('journal_lines__party_id__parties__id');

  $$PartiesTableProcessedTableManager? get partyId {
    final $_column = $_itemColumn<String>('party_id');
    if ($_column == null) return null;
    final manager = $$PartiesTableTableManager(
      $_db,
      $_db.parties,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_partyIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$JournalLinesTableFilterComposer
    extends Composer<_$AppDatabase, $JournalLinesTable> {
  $$JournalLinesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get accountType => $composableBuilder(
    column: $table.accountType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get debitPaisa => $composableBuilder(
    column: $table.debitPaisa,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get creditPaisa => $composableBuilder(
    column: $table.creditPaisa,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get memo => $composableBuilder(
    column: $table.memo,
    builder: (column) => ColumnFilters(column),
  );

  $$JournalEntriesTableFilterComposer get entryId {
    final $$JournalEntriesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.entryId,
      referencedTable: $db.journalEntries,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$JournalEntriesTableFilterComposer(
            $db: $db,
            $table: $db.journalEntries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$BankAccountsTableFilterComposer get accountId {
    final $$BankAccountsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.bankAccounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BankAccountsTableFilterComposer(
            $db: $db,
            $table: $db.bankAccounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$PartiesTableFilterComposer get partyId {
    final $$PartiesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.partyId,
      referencedTable: $db.parties,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PartiesTableFilterComposer(
            $db: $db,
            $table: $db.parties,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$JournalLinesTableOrderingComposer
    extends Composer<_$AppDatabase, $JournalLinesTable> {
  $$JournalLinesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get accountType => $composableBuilder(
    column: $table.accountType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get debitPaisa => $composableBuilder(
    column: $table.debitPaisa,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get creditPaisa => $composableBuilder(
    column: $table.creditPaisa,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get memo => $composableBuilder(
    column: $table.memo,
    builder: (column) => ColumnOrderings(column),
  );

  $$JournalEntriesTableOrderingComposer get entryId {
    final $$JournalEntriesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.entryId,
      referencedTable: $db.journalEntries,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$JournalEntriesTableOrderingComposer(
            $db: $db,
            $table: $db.journalEntries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$BankAccountsTableOrderingComposer get accountId {
    final $$BankAccountsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.bankAccounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BankAccountsTableOrderingComposer(
            $db: $db,
            $table: $db.bankAccounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$PartiesTableOrderingComposer get partyId {
    final $$PartiesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.partyId,
      referencedTable: $db.parties,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PartiesTableOrderingComposer(
            $db: $db,
            $table: $db.parties,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$JournalLinesTableAnnotationComposer
    extends Composer<_$AppDatabase, $JournalLinesTable> {
  $$JournalLinesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get accountType => $composableBuilder(
    column: $table.accountType,
    builder: (column) => column,
  );

  GeneratedColumn<int> get debitPaisa => $composableBuilder(
    column: $table.debitPaisa,
    builder: (column) => column,
  );

  GeneratedColumn<int> get creditPaisa => $composableBuilder(
    column: $table.creditPaisa,
    builder: (column) => column,
  );

  GeneratedColumn<String> get memo =>
      $composableBuilder(column: $table.memo, builder: (column) => column);

  $$JournalEntriesTableAnnotationComposer get entryId {
    final $$JournalEntriesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.entryId,
      referencedTable: $db.journalEntries,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$JournalEntriesTableAnnotationComposer(
            $db: $db,
            $table: $db.journalEntries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$BankAccountsTableAnnotationComposer get accountId {
    final $$BankAccountsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.bankAccounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BankAccountsTableAnnotationComposer(
            $db: $db,
            $table: $db.bankAccounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$PartiesTableAnnotationComposer get partyId {
    final $$PartiesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.partyId,
      referencedTable: $db.parties,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PartiesTableAnnotationComposer(
            $db: $db,
            $table: $db.parties,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$JournalLinesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $JournalLinesTable,
          JournalLine,
          $$JournalLinesTableFilterComposer,
          $$JournalLinesTableOrderingComposer,
          $$JournalLinesTableAnnotationComposer,
          $$JournalLinesTableCreateCompanionBuilder,
          $$JournalLinesTableUpdateCompanionBuilder,
          (JournalLine, $$JournalLinesTableReferences),
          JournalLine,
          PrefetchHooks Function({bool entryId, bool accountId, bool partyId})
        > {
  $$JournalLinesTableTableManager(_$AppDatabase db, $JournalLinesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$JournalLinesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$JournalLinesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$JournalLinesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> entryId = const Value.absent(),
                Value<String?> accountId = const Value.absent(),
                Value<String?> partyId = const Value.absent(),
                Value<String> accountType = const Value.absent(),
                Value<int> debitPaisa = const Value.absent(),
                Value<int> creditPaisa = const Value.absent(),
                Value<String?> memo = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => JournalLinesCompanion(
                id: id,
                entryId: entryId,
                accountId: accountId,
                partyId: partyId,
                accountType: accountType,
                debitPaisa: debitPaisa,
                creditPaisa: creditPaisa,
                memo: memo,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String entryId,
                Value<String?> accountId = const Value.absent(),
                Value<String?> partyId = const Value.absent(),
                required String accountType,
                Value<int> debitPaisa = const Value.absent(),
                Value<int> creditPaisa = const Value.absent(),
                Value<String?> memo = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => JournalLinesCompanion.insert(
                id: id,
                entryId: entryId,
                accountId: accountId,
                partyId: partyId,
                accountType: accountType,
                debitPaisa: debitPaisa,
                creditPaisa: creditPaisa,
                memo: memo,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$JournalLinesTable, JournalLine>(table),
                  $$JournalLinesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({entryId = false, accountId = false, partyId = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (entryId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.entryId,
                            referencedTable: $$JournalLinesTableReferences
                                ._entryIdTable(db),
                            referencedColumn: $$JournalLinesTableReferences
                                ._entryIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (accountId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.accountId,
                            referencedTable: $$JournalLinesTableReferences
                                ._accountIdTable(db),
                            referencedColumn: $$JournalLinesTableReferences
                                ._accountIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (partyId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.partyId,
                            referencedTable: $$JournalLinesTableReferences
                                ._partyIdTable(db),
                            referencedColumn: $$JournalLinesTableReferences
                                ._partyIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [];
                  },
                );
              },
        ),
      );
}

typedef $$JournalLinesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $JournalLinesTable,
      JournalLine,
      $$JournalLinesTableFilterComposer,
      $$JournalLinesTableOrderingComposer,
      $$JournalLinesTableAnnotationComposer,
      $$JournalLinesTableCreateCompanionBuilder,
      $$JournalLinesTableUpdateCompanionBuilder,
      (JournalLine, $$JournalLinesTableReferences),
      JournalLine,
      PrefetchHooks Function({bool entryId, bool accountId, bool partyId})
    >;
typedef $$SyncOutboxTableCreateCompanionBuilder = SyncOutboxCompanion Function({
  required String id,
  required String operationId,
  required String aggregateType,
  required String aggregateId,
  required String eventType,
  required String payloadJson,
  Value<String> payloadHash,
  Value<String> status,
  Value<int> retryCount,
  Value<String?> lastError,
  Value<DateTime?> nextRetryAt,
  Value<String?> dealerId,
  Value<String?> deviceId,
  Value<int> schemaVersion,
  required DateTime createdAt,
  Value<DateTime?> syncedAt,
  Value<String?> remoteCommitId,
  Value<String?> remoteAckJson,
  Value<int> rowid,
});
typedef $$SyncOutboxTableUpdateCompanionBuilder = SyncOutboxCompanion Function({
  Value<String> id,
  Value<String> operationId,
  Value<String> aggregateType,
  Value<String> aggregateId,
  Value<String> eventType,
  Value<String> payloadJson,
  Value<String> payloadHash,
  Value<String> status,
  Value<int> retryCount,
  Value<String?> lastError,
  Value<DateTime?> nextRetryAt,
  Value<String?> dealerId,
  Value<String?> deviceId,
  Value<int> schemaVersion,
  Value<DateTime> createdAt,
  Value<DateTime?> syncedAt,
  Value<String?> remoteCommitId,
  Value<String?> remoteAckJson,
  Value<int> rowid,
});

class $$SyncOutboxTableFilterComposer
    extends Composer<_$AppDatabase, $SyncOutboxTable> {
  $$SyncOutboxTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get aggregateType => $composableBuilder(
    column: $table.aggregateType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get aggregateId => $composableBuilder(
    column: $table.aggregateId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get eventType => $composableBuilder(
    column: $table.eventType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadHash => $composableBuilder(
    column: $table.payloadHash,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get retryCount => $composableBuilder(
    column: $table.retryCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get nextRetryAt => $composableBuilder(
    column: $table.nextRetryAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dealerId => $composableBuilder(
    column: $table.dealerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get schemaVersion => $composableBuilder(
    column: $table.schemaVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get syncedAt => $composableBuilder(
    column: $table.syncedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get remoteCommitId => $composableBuilder(
    column: $table.remoteCommitId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get remoteAckJson => $composableBuilder(
    column: $table.remoteAckJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncOutboxTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncOutboxTable> {
  $$SyncOutboxTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get aggregateType => $composableBuilder(
    column: $table.aggregateType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get aggregateId => $composableBuilder(
    column: $table.aggregateId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get eventType => $composableBuilder(
    column: $table.eventType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadHash => $composableBuilder(
    column: $table.payloadHash,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get retryCount => $composableBuilder(
    column: $table.retryCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get nextRetryAt => $composableBuilder(
    column: $table.nextRetryAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dealerId => $composableBuilder(
    column: $table.dealerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get schemaVersion => $composableBuilder(
    column: $table.schemaVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get syncedAt => $composableBuilder(
    column: $table.syncedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get remoteCommitId => $composableBuilder(
    column: $table.remoteCommitId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get remoteAckJson => $composableBuilder(
    column: $table.remoteAckJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncOutboxTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncOutboxTable> {
  $$SyncOutboxTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get aggregateType => $composableBuilder(
    column: $table.aggregateType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get aggregateId => $composableBuilder(
    column: $table.aggregateId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get eventType =>
      $composableBuilder(column: $table.eventType, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payloadHash => $composableBuilder(
    column: $table.payloadHash,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get retryCount => $composableBuilder(
    column: $table.retryCount,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastError =>
      $composableBuilder(column: $table.lastError, builder: (column) => column);

  GeneratedColumn<DateTime> get nextRetryAt => $composableBuilder(
    column: $table.nextRetryAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get dealerId =>
      $composableBuilder(column: $table.dealerId, builder: (column) => column);

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<int> get schemaVersion => $composableBuilder(
    column: $table.schemaVersion,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get syncedAt =>
      $composableBuilder(column: $table.syncedAt, builder: (column) => column);

  GeneratedColumn<String> get remoteCommitId => $composableBuilder(
    column: $table.remoteCommitId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get remoteAckJson => $composableBuilder(
    column: $table.remoteAckJson,
    builder: (column) => column,
  );
}

class $$SyncOutboxTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncOutboxTable,
          SyncOutboxData,
          $$SyncOutboxTableFilterComposer,
          $$SyncOutboxTableOrderingComposer,
          $$SyncOutboxTableAnnotationComposer,
          $$SyncOutboxTableCreateCompanionBuilder,
          $$SyncOutboxTableUpdateCompanionBuilder,
          (
            SyncOutboxData,
            BaseReferences<_$AppDatabase, $SyncOutboxTable, SyncOutboxData>,
          ),
          SyncOutboxData,
          PrefetchHooks Function()
        > {
  $$SyncOutboxTableTableManager(_$AppDatabase db, $SyncOutboxTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncOutboxTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncOutboxTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncOutboxTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> operationId = const Value.absent(),
                Value<String> aggregateType = const Value.absent(),
                Value<String> aggregateId = const Value.absent(),
                Value<String> eventType = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<String> payloadHash = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> retryCount = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                Value<DateTime?> nextRetryAt = const Value.absent(),
                Value<String?> dealerId = const Value.absent(),
                Value<String?> deviceId = const Value.absent(),
                Value<int> schemaVersion = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime?> syncedAt = const Value.absent(),
                Value<String?> remoteCommitId = const Value.absent(),
                Value<String?> remoteAckJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncOutboxCompanion(
                id: id,
                operationId: operationId,
                aggregateType: aggregateType,
                aggregateId: aggregateId,
                eventType: eventType,
                payloadJson: payloadJson,
                payloadHash: payloadHash,
                status: status,
                retryCount: retryCount,
                lastError: lastError,
                nextRetryAt: nextRetryAt,
                dealerId: dealerId,
                deviceId: deviceId,
                schemaVersion: schemaVersion,
                createdAt: createdAt,
                syncedAt: syncedAt,
                remoteCommitId: remoteCommitId,
                remoteAckJson: remoteAckJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String operationId,
                required String aggregateType,
                required String aggregateId,
                required String eventType,
                required String payloadJson,
                Value<String> payloadHash = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> retryCount = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                Value<DateTime?> nextRetryAt = const Value.absent(),
                Value<String?> dealerId = const Value.absent(),
                Value<String?> deviceId = const Value.absent(),
                Value<int> schemaVersion = const Value.absent(),
                required DateTime createdAt,
                Value<DateTime?> syncedAt = const Value.absent(),
                Value<String?> remoteCommitId = const Value.absent(),
                Value<String?> remoteAckJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncOutboxCompanion.insert(
                id: id,
                operationId: operationId,
                aggregateType: aggregateType,
                aggregateId: aggregateId,
                eventType: eventType,
                payloadJson: payloadJson,
                payloadHash: payloadHash,
                status: status,
                retryCount: retryCount,
                lastError: lastError,
                nextRetryAt: nextRetryAt,
                dealerId: dealerId,
                deviceId: deviceId,
                schemaVersion: schemaVersion,
                createdAt: createdAt,
                syncedAt: syncedAt,
                remoteCommitId: remoteCommitId,
                remoteAckJson: remoteAckJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncOutboxTable, SyncOutboxData>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $SyncOutboxTable,
                    SyncOutboxData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncOutboxTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncOutboxTable,
      SyncOutboxData,
      $$SyncOutboxTableFilterComposer,
      $$SyncOutboxTableOrderingComposer,
      $$SyncOutboxTableAnnotationComposer,
      $$SyncOutboxTableCreateCompanionBuilder,
      $$SyncOutboxTableUpdateCompanionBuilder,
      (
        SyncOutboxData,
        BaseReferences<_$AppDatabase, $SyncOutboxTable, SyncOutboxData>,
      ),
      SyncOutboxData,
      PrefetchHooks Function()
    >;
typedef $$SyncWatermarksTableCreateCompanionBuilder =
    SyncWatermarksCompanion Function({
      required String streamName,
      Value<String?> lastAckOperationId,
      Value<String?> lastCursor,
      Value<int> lastSequence,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$SyncWatermarksTableUpdateCompanionBuilder =
    SyncWatermarksCompanion Function({
      Value<String> streamName,
      Value<String?> lastAckOperationId,
      Value<String?> lastCursor,
      Value<int> lastSequence,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$SyncWatermarksTableFilterComposer
    extends Composer<_$AppDatabase, $SyncWatermarksTable> {
  $$SyncWatermarksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get streamName => $composableBuilder(
    column: $table.streamName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastAckOperationId => $composableBuilder(
    column: $table.lastAckOperationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastCursor => $composableBuilder(
    column: $table.lastCursor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastSequence => $composableBuilder(
    column: $table.lastSequence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncWatermarksTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncWatermarksTable> {
  $$SyncWatermarksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get streamName => $composableBuilder(
    column: $table.streamName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastAckOperationId => $composableBuilder(
    column: $table.lastAckOperationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastCursor => $composableBuilder(
    column: $table.lastCursor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastSequence => $composableBuilder(
    column: $table.lastSequence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncWatermarksTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncWatermarksTable> {
  $$SyncWatermarksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get streamName => $composableBuilder(
    column: $table.streamName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastAckOperationId => $composableBuilder(
    column: $table.lastAckOperationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastCursor => $composableBuilder(
    column: $table.lastCursor,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastSequence => $composableBuilder(
    column: $table.lastSequence,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$SyncWatermarksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncWatermarksTable,
          SyncWatermark,
          $$SyncWatermarksTableFilterComposer,
          $$SyncWatermarksTableOrderingComposer,
          $$SyncWatermarksTableAnnotationComposer,
          $$SyncWatermarksTableCreateCompanionBuilder,
          $$SyncWatermarksTableUpdateCompanionBuilder,
          (
            SyncWatermark,
            BaseReferences<_$AppDatabase, $SyncWatermarksTable, SyncWatermark>,
          ),
          SyncWatermark,
          PrefetchHooks Function()
        > {
  $$SyncWatermarksTableTableManager(
    _$AppDatabase db,
    $SyncWatermarksTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncWatermarksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncWatermarksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncWatermarksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> streamName = const Value.absent(),
                Value<String?> lastAckOperationId = const Value.absent(),
                Value<String?> lastCursor = const Value.absent(),
                Value<int> lastSequence = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncWatermarksCompanion(
                streamName: streamName,
                lastAckOperationId: lastAckOperationId,
                lastCursor: lastCursor,
                lastSequence: lastSequence,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String streamName,
                Value<String?> lastAckOperationId = const Value.absent(),
                Value<String?> lastCursor = const Value.absent(),
                Value<int> lastSequence = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => SyncWatermarksCompanion.insert(
                streamName: streamName,
                lastAckOperationId: lastAckOperationId,
                lastCursor: lastCursor,
                lastSequence: lastSequence,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncWatermarksTable, SyncWatermark>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $SyncWatermarksTable,
                    SyncWatermark
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncWatermarksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncWatermarksTable,
      SyncWatermark,
      $$SyncWatermarksTableFilterComposer,
      $$SyncWatermarksTableOrderingComposer,
      $$SyncWatermarksTableAnnotationComposer,
      $$SyncWatermarksTableCreateCompanionBuilder,
      $$SyncWatermarksTableUpdateCompanionBuilder,
      (
        SyncWatermark,
        BaseReferences<_$AppDatabase, $SyncWatermarksTable, SyncWatermark>,
      ),
      SyncWatermark,
      PrefetchHooks Function()
    >;
typedef $$InboxDedupTableCreateCompanionBuilder = InboxDedupCompanion Function({
  required String operationId,
  required DateTime processedAt,
  Value<String?> payloadHash,
  Value<int> rowid,
});
typedef $$InboxDedupTableUpdateCompanionBuilder = InboxDedupCompanion Function({
  Value<String> operationId,
  Value<DateTime> processedAt,
  Value<String?> payloadHash,
  Value<int> rowid,
});

class $$InboxDedupTableFilterComposer
    extends Composer<_$AppDatabase, $InboxDedupTable> {
  $$InboxDedupTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get processedAt => $composableBuilder(
    column: $table.processedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadHash => $composableBuilder(
    column: $table.payloadHash,
    builder: (column) => ColumnFilters(column),
  );
}

class $$InboxDedupTableOrderingComposer
    extends Composer<_$AppDatabase, $InboxDedupTable> {
  $$InboxDedupTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get processedAt => $composableBuilder(
    column: $table.processedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadHash => $composableBuilder(
    column: $table.payloadHash,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$InboxDedupTableAnnotationComposer
    extends Composer<_$AppDatabase, $InboxDedupTable> {
  $$InboxDedupTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get processedAt => $composableBuilder(
    column: $table.processedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payloadHash => $composableBuilder(
    column: $table.payloadHash,
    builder: (column) => column,
  );
}

class $$InboxDedupTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $InboxDedupTable,
          InboxDedupData,
          $$InboxDedupTableFilterComposer,
          $$InboxDedupTableOrderingComposer,
          $$InboxDedupTableAnnotationComposer,
          $$InboxDedupTableCreateCompanionBuilder,
          $$InboxDedupTableUpdateCompanionBuilder,
          (
            InboxDedupData,
            BaseReferences<_$AppDatabase, $InboxDedupTable, InboxDedupData>,
          ),
          InboxDedupData,
          PrefetchHooks Function()
        > {
  $$InboxDedupTableTableManager(_$AppDatabase db, $InboxDedupTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$InboxDedupTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$InboxDedupTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$InboxDedupTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> operationId = const Value.absent(),
                Value<DateTime> processedAt = const Value.absent(),
                Value<String?> payloadHash = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => InboxDedupCompanion(
                operationId: operationId,
                processedAt: processedAt,
                payloadHash: payloadHash,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String operationId,
                required DateTime processedAt,
                Value<String?> payloadHash = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => InboxDedupCompanion.insert(
                operationId: operationId,
                processedAt: processedAt,
                payloadHash: payloadHash,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$InboxDedupTable, InboxDedupData>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $InboxDedupTable,
                    InboxDedupData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$InboxDedupTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $InboxDedupTable,
      InboxDedupData,
      $$InboxDedupTableFilterComposer,
      $$InboxDedupTableOrderingComposer,
      $$InboxDedupTableAnnotationComposer,
      $$InboxDedupTableCreateCompanionBuilder,
      $$InboxDedupTableUpdateCompanionBuilder,
      (
        InboxDedupData,
        BaseReferences<_$AppDatabase, $InboxDedupTable, InboxDedupData>,
      ),
      InboxDedupData,
      PrefetchHooks Function()
    >;
typedef $$SyncConflictsTableCreateCompanionBuilder =
    SyncConflictsCompanion Function({
      required String id,
      required String operationId,
      required String conflictType,
      required String detailsJson,
      Value<String> status,
      Value<DateTime?> resolvedAt,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$SyncConflictsTableUpdateCompanionBuilder =
    SyncConflictsCompanion Function({
      Value<String> id,
      Value<String> operationId,
      Value<String> conflictType,
      Value<String> detailsJson,
      Value<String> status,
      Value<DateTime?> resolvedAt,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

class $$SyncConflictsTableFilterComposer
    extends Composer<_$AppDatabase, $SyncConflictsTable> {
  $$SyncConflictsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get conflictType => $composableBuilder(
    column: $table.conflictType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get detailsJson => $composableBuilder(
    column: $table.detailsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get resolvedAt => $composableBuilder(
    column: $table.resolvedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncConflictsTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncConflictsTable> {
  $$SyncConflictsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get conflictType => $composableBuilder(
    column: $table.conflictType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get detailsJson => $composableBuilder(
    column: $table.detailsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get resolvedAt => $composableBuilder(
    column: $table.resolvedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncConflictsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncConflictsTable> {
  $$SyncConflictsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get conflictType => $composableBuilder(
    column: $table.conflictType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get detailsJson => $composableBuilder(
    column: $table.detailsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<DateTime> get resolvedAt => $composableBuilder(
    column: $table.resolvedAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$SyncConflictsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncConflictsTable,
          SyncConflict,
          $$SyncConflictsTableFilterComposer,
          $$SyncConflictsTableOrderingComposer,
          $$SyncConflictsTableAnnotationComposer,
          $$SyncConflictsTableCreateCompanionBuilder,
          $$SyncConflictsTableUpdateCompanionBuilder,
          (
            SyncConflict,
            BaseReferences<_$AppDatabase, $SyncConflictsTable, SyncConflict>,
          ),
          SyncConflict,
          PrefetchHooks Function()
        > {
  $$SyncConflictsTableTableManager(_$AppDatabase db, $SyncConflictsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncConflictsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncConflictsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncConflictsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> operationId = const Value.absent(),
                Value<String> conflictType = const Value.absent(),
                Value<String> detailsJson = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<DateTime?> resolvedAt = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncConflictsCompanion(
                id: id,
                operationId: operationId,
                conflictType: conflictType,
                detailsJson: detailsJson,
                status: status,
                resolvedAt: resolvedAt,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String operationId,
                required String conflictType,
                required String detailsJson,
                Value<String> status = const Value.absent(),
                Value<DateTime?> resolvedAt = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => SyncConflictsCompanion.insert(
                id: id,
                operationId: operationId,
                conflictType: conflictType,
                detailsJson: detailsJson,
                status: status,
                resolvedAt: resolvedAt,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncConflictsTable, SyncConflict>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $SyncConflictsTable,
                    SyncConflict
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncConflictsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncConflictsTable,
      SyncConflict,
      $$SyncConflictsTableFilterComposer,
      $$SyncConflictsTableOrderingComposer,
      $$SyncConflictsTableAnnotationComposer,
      $$SyncConflictsTableCreateCompanionBuilder,
      $$SyncConflictsTableUpdateCompanionBuilder,
      (
        SyncConflict,
        BaseReferences<_$AppDatabase, $SyncConflictsTable, SyncConflict>,
      ),
      SyncConflict,
      PrefetchHooks Function()
    >;
typedef $$SyncDependencyQueueTableCreateCompanionBuilder =
    SyncDependencyQueueCompanion Function({
      required String id,
      required String operationId,
      required String missingAggregateType,
      required String missingAggregateId,
      required String eventJson,
      Value<int> retryAttempts,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$SyncDependencyQueueTableUpdateCompanionBuilder =
    SyncDependencyQueueCompanion Function({
      Value<String> id,
      Value<String> operationId,
      Value<String> missingAggregateType,
      Value<String> missingAggregateId,
      Value<String> eventJson,
      Value<int> retryAttempts,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

class $$SyncDependencyQueueTableFilterComposer
    extends Composer<_$AppDatabase, $SyncDependencyQueueTable> {
  $$SyncDependencyQueueTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get missingAggregateType => $composableBuilder(
    column: $table.missingAggregateType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get missingAggregateId => $composableBuilder(
    column: $table.missingAggregateId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get eventJson => $composableBuilder(
    column: $table.eventJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get retryAttempts => $composableBuilder(
    column: $table.retryAttempts,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncDependencyQueueTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncDependencyQueueTable> {
  $$SyncDependencyQueueTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get missingAggregateType => $composableBuilder(
    column: $table.missingAggregateType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get missingAggregateId => $composableBuilder(
    column: $table.missingAggregateId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get eventJson => $composableBuilder(
    column: $table.eventJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get retryAttempts => $composableBuilder(
    column: $table.retryAttempts,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncDependencyQueueTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncDependencyQueueTable> {
  $$SyncDependencyQueueTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get missingAggregateType => $composableBuilder(
    column: $table.missingAggregateType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get missingAggregateId => $composableBuilder(
    column: $table.missingAggregateId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get eventJson =>
      $composableBuilder(column: $table.eventJson, builder: (column) => column);

  GeneratedColumn<int> get retryAttempts => $composableBuilder(
    column: $table.retryAttempts,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$SyncDependencyQueueTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncDependencyQueueTable,
          SyncDependencyQueueData,
          $$SyncDependencyQueueTableFilterComposer,
          $$SyncDependencyQueueTableOrderingComposer,
          $$SyncDependencyQueueTableAnnotationComposer,
          $$SyncDependencyQueueTableCreateCompanionBuilder,
          $$SyncDependencyQueueTableUpdateCompanionBuilder,
          (
            SyncDependencyQueueData,
            BaseReferences<
              _$AppDatabase,
              $SyncDependencyQueueTable,
              SyncDependencyQueueData
            >,
          ),
          SyncDependencyQueueData,
          PrefetchHooks Function()
        > {
  $$SyncDependencyQueueTableTableManager(
    _$AppDatabase db,
    $SyncDependencyQueueTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncDependencyQueueTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncDependencyQueueTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$SyncDependencyQueueTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> operationId = const Value.absent(),
                Value<String> missingAggregateType = const Value.absent(),
                Value<String> missingAggregateId = const Value.absent(),
                Value<String> eventJson = const Value.absent(),
                Value<int> retryAttempts = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncDependencyQueueCompanion(
                id: id,
                operationId: operationId,
                missingAggregateType: missingAggregateType,
                missingAggregateId: missingAggregateId,
                eventJson: eventJson,
                retryAttempts: retryAttempts,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String operationId,
                required String missingAggregateType,
                required String missingAggregateId,
                required String eventJson,
                Value<int> retryAttempts = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => SyncDependencyQueueCompanion.insert(
                id: id,
                operationId: operationId,
                missingAggregateType: missingAggregateType,
                missingAggregateId: missingAggregateId,
                eventJson: eventJson,
                retryAttempts: retryAttempts,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $SyncDependencyQueueTable,
                    SyncDependencyQueueData
                  >(table),
                  BaseReferences<
                    _$AppDatabase,
                    $SyncDependencyQueueTable,
                    SyncDependencyQueueData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncDependencyQueueTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncDependencyQueueTable,
      SyncDependencyQueueData,
      $$SyncDependencyQueueTableFilterComposer,
      $$SyncDependencyQueueTableOrderingComposer,
      $$SyncDependencyQueueTableAnnotationComposer,
      $$SyncDependencyQueueTableCreateCompanionBuilder,
      $$SyncDependencyQueueTableUpdateCompanionBuilder,
      (
        SyncDependencyQueueData,
        BaseReferences<
          _$AppDatabase,
          $SyncDependencyQueueTable,
          SyncDependencyQueueData
        >,
      ),
      SyncDependencyQueueData,
      PrefetchHooks Function()
    >;
typedef $$AuditLogsTableCreateCompanionBuilder = AuditLogsCompanion Function({
  required String id,
  Value<String?> operationId,
  Value<String?> actorUid,
  Value<String?> deviceId,
  required String action,
  required String entityType,
  required String entityId,
  Value<String?> reason,
  Value<String?> metadataJson,
  required DateTime createdAt,
  Value<int> rowid,
});
typedef $$AuditLogsTableUpdateCompanionBuilder = AuditLogsCompanion Function({
  Value<String> id,
  Value<String?> operationId,
  Value<String?> actorUid,
  Value<String?> deviceId,
  Value<String> action,
  Value<String> entityType,
  Value<String> entityId,
  Value<String?> reason,
  Value<String?> metadataJson,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

class $$AuditLogsTableFilterComposer
    extends Composer<_$AppDatabase, $AuditLogsTable> {
  $$AuditLogsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get actorUid => $composableBuilder(
    column: $table.actorUid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get action => $composableBuilder(
    column: $table.action,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get metadataJson => $composableBuilder(
    column: $table.metadataJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AuditLogsTableOrderingComposer
    extends Composer<_$AppDatabase, $AuditLogsTable> {
  $$AuditLogsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get actorUid => $composableBuilder(
    column: $table.actorUid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get action => $composableBuilder(
    column: $table.action,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get metadataJson => $composableBuilder(
    column: $table.metadataJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AuditLogsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AuditLogsTable> {
  $$AuditLogsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get actorUid =>
      $composableBuilder(column: $table.actorUid, builder: (column) => column);

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<String> get action =>
      $composableBuilder(column: $table.action, builder: (column) => column);

  GeneratedColumn<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get entityId =>
      $composableBuilder(column: $table.entityId, builder: (column) => column);

  GeneratedColumn<String> get reason =>
      $composableBuilder(column: $table.reason, builder: (column) => column);

  GeneratedColumn<String> get metadataJson => $composableBuilder(
    column: $table.metadataJson,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$AuditLogsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AuditLogsTable,
          AuditLog,
          $$AuditLogsTableFilterComposer,
          $$AuditLogsTableOrderingComposer,
          $$AuditLogsTableAnnotationComposer,
          $$AuditLogsTableCreateCompanionBuilder,
          $$AuditLogsTableUpdateCompanionBuilder,
          (AuditLog, BaseReferences<_$AppDatabase, $AuditLogsTable, AuditLog>),
          AuditLog,
          PrefetchHooks Function()
        > {
  $$AuditLogsTableTableManager(_$AppDatabase db, $AuditLogsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AuditLogsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AuditLogsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AuditLogsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> operationId = const Value.absent(),
                Value<String?> actorUid = const Value.absent(),
                Value<String?> deviceId = const Value.absent(),
                Value<String> action = const Value.absent(),
                Value<String> entityType = const Value.absent(),
                Value<String> entityId = const Value.absent(),
                Value<String?> reason = const Value.absent(),
                Value<String?> metadataJson = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AuditLogsCompanion(
                id: id,
                operationId: operationId,
                actorUid: actorUid,
                deviceId: deviceId,
                action: action,
                entityType: entityType,
                entityId: entityId,
                reason: reason,
                metadataJson: metadataJson,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> operationId = const Value.absent(),
                Value<String?> actorUid = const Value.absent(),
                Value<String?> deviceId = const Value.absent(),
                required String action,
                required String entityType,
                required String entityId,
                Value<String?> reason = const Value.absent(),
                Value<String?> metadataJson = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => AuditLogsCompanion.insert(
                id: id,
                operationId: operationId,
                actorUid: actorUid,
                deviceId: deviceId,
                action: action,
                entityType: entityType,
                entityId: entityId,
                reason: reason,
                metadataJson: metadataJson,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AuditLogsTable, AuditLog>(table),
                  BaseReferences<_$AppDatabase, $AuditLogsTable, AuditLog>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AuditLogsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AuditLogsTable,
      AuditLog,
      $$AuditLogsTableFilterComposer,
      $$AuditLogsTableOrderingComposer,
      $$AuditLogsTableAnnotationComposer,
      $$AuditLogsTableCreateCompanionBuilder,
      $$AuditLogsTableUpdateCompanionBuilder,
      (AuditLog, BaseReferences<_$AppDatabase, $AuditLogsTable, AuditLog>),
      AuditLog,
      PrefetchHooks Function()
    >;
typedef $$TransactionCorrectionsTableCreateCompanionBuilder =
    TransactionCorrectionsCompanion Function({
      required String id,
      Value<String?> dealerId,
      required String transactionType,
      required String originalTransactionId,
      Value<String?> originalOperationId,
      Value<String?> originalJournalEntryId,
      Value<String?> reversalJournalEntryId,
      Value<String?> reversalOperationId,
      Value<String?> replacementTransactionId,
      Value<String?> replacementOperationId,
      Value<String?> replacementJournalEntryId,
      Value<String?> relatedDealId,
      Value<String?> replacementDealId,
      required String reason,
      required String postingDate,
      Value<String> status,
      Value<String?> previousCorrectionId,
      Value<String?> replacementSummaryJson,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$TransactionCorrectionsTableUpdateCompanionBuilder =
    TransactionCorrectionsCompanion Function({
      Value<String> id,
      Value<String?> dealerId,
      Value<String> transactionType,
      Value<String> originalTransactionId,
      Value<String?> originalOperationId,
      Value<String?> originalJournalEntryId,
      Value<String?> reversalJournalEntryId,
      Value<String?> reversalOperationId,
      Value<String?> replacementTransactionId,
      Value<String?> replacementOperationId,
      Value<String?> replacementJournalEntryId,
      Value<String?> relatedDealId,
      Value<String?> replacementDealId,
      Value<String> reason,
      Value<String> postingDate,
      Value<String> status,
      Value<String?> previousCorrectionId,
      Value<String?> replacementSummaryJson,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

class $$TransactionCorrectionsTableFilterComposer
    extends Composer<_$AppDatabase, $TransactionCorrectionsTable> {
  $$TransactionCorrectionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dealerId => $composableBuilder(
    column: $table.dealerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get transactionType => $composableBuilder(
    column: $table.transactionType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get originalTransactionId => $composableBuilder(
    column: $table.originalTransactionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get originalOperationId => $composableBuilder(
    column: $table.originalOperationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get originalJournalEntryId => $composableBuilder(
    column: $table.originalJournalEntryId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reversalJournalEntryId => $composableBuilder(
    column: $table.reversalJournalEntryId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reversalOperationId => $composableBuilder(
    column: $table.reversalOperationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get replacementTransactionId => $composableBuilder(
    column: $table.replacementTransactionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get replacementOperationId => $composableBuilder(
    column: $table.replacementOperationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get replacementJournalEntryId => $composableBuilder(
    column: $table.replacementJournalEntryId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get relatedDealId => $composableBuilder(
    column: $table.relatedDealId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get replacementDealId => $composableBuilder(
    column: $table.replacementDealId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get postingDate => $composableBuilder(
    column: $table.postingDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get previousCorrectionId => $composableBuilder(
    column: $table.previousCorrectionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get replacementSummaryJson => $composableBuilder(
    column: $table.replacementSummaryJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TransactionCorrectionsTableOrderingComposer
    extends Composer<_$AppDatabase, $TransactionCorrectionsTable> {
  $$TransactionCorrectionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dealerId => $composableBuilder(
    column: $table.dealerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get transactionType => $composableBuilder(
    column: $table.transactionType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get originalTransactionId => $composableBuilder(
    column: $table.originalTransactionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get originalOperationId => $composableBuilder(
    column: $table.originalOperationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get originalJournalEntryId => $composableBuilder(
    column: $table.originalJournalEntryId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reversalJournalEntryId => $composableBuilder(
    column: $table.reversalJournalEntryId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reversalOperationId => $composableBuilder(
    column: $table.reversalOperationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get replacementTransactionId => $composableBuilder(
    column: $table.replacementTransactionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get replacementOperationId => $composableBuilder(
    column: $table.replacementOperationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get replacementJournalEntryId => $composableBuilder(
    column: $table.replacementJournalEntryId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get relatedDealId => $composableBuilder(
    column: $table.relatedDealId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get replacementDealId => $composableBuilder(
    column: $table.replacementDealId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get postingDate => $composableBuilder(
    column: $table.postingDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get previousCorrectionId => $composableBuilder(
    column: $table.previousCorrectionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get replacementSummaryJson => $composableBuilder(
    column: $table.replacementSummaryJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TransactionCorrectionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $TransactionCorrectionsTable> {
  $$TransactionCorrectionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get dealerId =>
      $composableBuilder(column: $table.dealerId, builder: (column) => column);

  GeneratedColumn<String> get transactionType => $composableBuilder(
    column: $table.transactionType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get originalTransactionId => $composableBuilder(
    column: $table.originalTransactionId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get originalOperationId => $composableBuilder(
    column: $table.originalOperationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get originalJournalEntryId => $composableBuilder(
    column: $table.originalJournalEntryId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get reversalJournalEntryId => $composableBuilder(
    column: $table.reversalJournalEntryId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get reversalOperationId => $composableBuilder(
    column: $table.reversalOperationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get replacementTransactionId => $composableBuilder(
    column: $table.replacementTransactionId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get replacementOperationId => $composableBuilder(
    column: $table.replacementOperationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get replacementJournalEntryId => $composableBuilder(
    column: $table.replacementJournalEntryId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get relatedDealId => $composableBuilder(
    column: $table.relatedDealId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get replacementDealId => $composableBuilder(
    column: $table.replacementDealId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get reason =>
      $composableBuilder(column: $table.reason, builder: (column) => column);

  GeneratedColumn<String> get postingDate => $composableBuilder(
    column: $table.postingDate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get previousCorrectionId => $composableBuilder(
    column: $table.previousCorrectionId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get replacementSummaryJson => $composableBuilder(
    column: $table.replacementSummaryJson,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$TransactionCorrectionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TransactionCorrectionsTable,
          TransactionCorrection,
          $$TransactionCorrectionsTableFilterComposer,
          $$TransactionCorrectionsTableOrderingComposer,
          $$TransactionCorrectionsTableAnnotationComposer,
          $$TransactionCorrectionsTableCreateCompanionBuilder,
          $$TransactionCorrectionsTableUpdateCompanionBuilder,
          (
            TransactionCorrection,
            BaseReferences<
              _$AppDatabase,
              $TransactionCorrectionsTable,
              TransactionCorrection
            >,
          ),
          TransactionCorrection,
          PrefetchHooks Function()
        > {
  $$TransactionCorrectionsTableTableManager(
    _$AppDatabase db,
    $TransactionCorrectionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TransactionCorrectionsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$TransactionCorrectionsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$TransactionCorrectionsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> dealerId = const Value.absent(),
                Value<String> transactionType = const Value.absent(),
                Value<String> originalTransactionId = const Value.absent(),
                Value<String?> originalOperationId = const Value.absent(),
                Value<String?> originalJournalEntryId = const Value.absent(),
                Value<String?> reversalJournalEntryId = const Value.absent(),
                Value<String?> reversalOperationId = const Value.absent(),
                Value<String?> replacementTransactionId = const Value.absent(),
                Value<String?> replacementOperationId = const Value.absent(),
                Value<String?> replacementJournalEntryId = const Value.absent(),
                Value<String?> relatedDealId = const Value.absent(),
                Value<String?> replacementDealId = const Value.absent(),
                Value<String> reason = const Value.absent(),
                Value<String> postingDate = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> previousCorrectionId = const Value.absent(),
                Value<String?> replacementSummaryJson = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TransactionCorrectionsCompanion(
                id: id,
                dealerId: dealerId,
                transactionType: transactionType,
                originalTransactionId: originalTransactionId,
                originalOperationId: originalOperationId,
                originalJournalEntryId: originalJournalEntryId,
                reversalJournalEntryId: reversalJournalEntryId,
                reversalOperationId: reversalOperationId,
                replacementTransactionId: replacementTransactionId,
                replacementOperationId: replacementOperationId,
                replacementJournalEntryId: replacementJournalEntryId,
                relatedDealId: relatedDealId,
                replacementDealId: replacementDealId,
                reason: reason,
                postingDate: postingDate,
                status: status,
                previousCorrectionId: previousCorrectionId,
                replacementSummaryJson: replacementSummaryJson,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> dealerId = const Value.absent(),
                required String transactionType,
                required String originalTransactionId,
                Value<String?> originalOperationId = const Value.absent(),
                Value<String?> originalJournalEntryId = const Value.absent(),
                Value<String?> reversalJournalEntryId = const Value.absent(),
                Value<String?> reversalOperationId = const Value.absent(),
                Value<String?> replacementTransactionId = const Value.absent(),
                Value<String?> replacementOperationId = const Value.absent(),
                Value<String?> replacementJournalEntryId = const Value.absent(),
                Value<String?> relatedDealId = const Value.absent(),
                Value<String?> replacementDealId = const Value.absent(),
                required String reason,
                required String postingDate,
                Value<String> status = const Value.absent(),
                Value<String?> previousCorrectionId = const Value.absent(),
                Value<String?> replacementSummaryJson = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => TransactionCorrectionsCompanion.insert(
                id: id,
                dealerId: dealerId,
                transactionType: transactionType,
                originalTransactionId: originalTransactionId,
                originalOperationId: originalOperationId,
                originalJournalEntryId: originalJournalEntryId,
                reversalJournalEntryId: reversalJournalEntryId,
                reversalOperationId: reversalOperationId,
                replacementTransactionId: replacementTransactionId,
                replacementOperationId: replacementOperationId,
                replacementJournalEntryId: replacementJournalEntryId,
                relatedDealId: relatedDealId,
                replacementDealId: replacementDealId,
                reason: reason,
                postingDate: postingDate,
                status: status,
                previousCorrectionId: previousCorrectionId,
                replacementSummaryJson: replacementSummaryJson,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $TransactionCorrectionsTable,
                    TransactionCorrection
                  >(table),
                  BaseReferences<
                    _$AppDatabase,
                    $TransactionCorrectionsTable,
                    TransactionCorrection
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TransactionCorrectionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TransactionCorrectionsTable,
      TransactionCorrection,
      $$TransactionCorrectionsTableFilterComposer,
      $$TransactionCorrectionsTableOrderingComposer,
      $$TransactionCorrectionsTableAnnotationComposer,
      $$TransactionCorrectionsTableCreateCompanionBuilder,
      $$TransactionCorrectionsTableUpdateCompanionBuilder,
      (
        TransactionCorrection,
        BaseReferences<
          _$AppDatabase,
          $TransactionCorrectionsTable,
          TransactionCorrection
        >,
      ),
      TransactionCorrection,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$DealerProfilesTableTableManager get dealerProfiles =>
      $$DealerProfilesTableTableManager(_db, _db.dealerProfiles);
  $$DevicesTableTableManager get devices =>
      $$DevicesTableTableManager(_db, _db.devices);
  $$SystemSettingsTableTableManager get systemSettings =>
      $$SystemSettingsTableTableManager(_db, _db.systemSettings);
  $$AccountingPeriodsTableTableManager get accountingPeriods =>
      $$AccountingPeriodsTableTableManager(_db, _db.accountingPeriods);
  $$PartiesTableTableManager get parties =>
      $$PartiesTableTableManager(_db, _db.parties);
  $$TrucksTableTableManager get trucks =>
      $$TrucksTableTableManager(_db, _db.trucks);
  $$DriversTableTableManager get drivers =>
      $$DriversTableTableManager(_db, _db.drivers);
  $$BankAccountsTableTableManager get bankAccounts =>
      $$BankAccountsTableTableManager(_db, _db.bankAccounts);
  $$DealsTableTableManager get deals =>
      $$DealsTableTableManager(_db, _db.deals);
  $$PurchasesTableTableManager get purchases =>
      $$PurchasesTableTableManager(_db, _db.purchases);
  $$SalesTableTableManager get sales =>
      $$SalesTableTableManager(_db, _db.sales);
  $$WeighmentsTableTableManager get weighments =>
      $$WeighmentsTableTableManager(_db, _db.weighments);
  $$DeliveriesTableTableManager get deliveries =>
      $$DeliveriesTableTableManager(_db, _db.deliveries);
  $$VirtualInventoryLotsTableTableManager get virtualInventoryLots =>
      $$VirtualInventoryLotsTableTableManager(_db, _db.virtualInventoryLots);
  $$PaymentVouchersTableTableManager get paymentVouchers =>
      $$PaymentVouchersTableTableManager(_db, _db.paymentVouchers);
  $$ExpenseVouchersTableTableManager get expenseVouchers =>
      $$ExpenseVouchersTableTableManager(_db, _db.expenseVouchers);
  $$ExpenseLinesTableTableManager get expenseLines =>
      $$ExpenseLinesTableTableManager(_db, _db.expenseLines);
  $$OwnerDrawingsTableTableManager get ownerDrawings =>
      $$OwnerDrawingsTableTableManager(_db, _db.ownerDrawings);
  $$JournalEntriesTableTableManager get journalEntries =>
      $$JournalEntriesTableTableManager(_db, _db.journalEntries);
  $$JournalLinesTableTableManager get journalLines =>
      $$JournalLinesTableTableManager(_db, _db.journalLines);
  $$SyncOutboxTableTableManager get syncOutbox =>
      $$SyncOutboxTableTableManager(_db, _db.syncOutbox);
  $$SyncWatermarksTableTableManager get syncWatermarks =>
      $$SyncWatermarksTableTableManager(_db, _db.syncWatermarks);
  $$InboxDedupTableTableManager get inboxDedup =>
      $$InboxDedupTableTableManager(_db, _db.inboxDedup);
  $$SyncConflictsTableTableManager get syncConflicts =>
      $$SyncConflictsTableTableManager(_db, _db.syncConflicts);
  $$SyncDependencyQueueTableTableManager get syncDependencyQueue =>
      $$SyncDependencyQueueTableTableManager(_db, _db.syncDependencyQueue);
  $$AuditLogsTableTableManager get auditLogs =>
      $$AuditLogsTableTableManager(_db, _db.auditLogs);
  $$TransactionCorrectionsTableTableManager get transactionCorrections =>
      $$TransactionCorrectionsTableTableManager(
        _db,
        _db.transactionCorrections,
      );
}
