import 'package:flutter/foundation.dart';

import 'app_failure.dart';

/// Sealed result container for modeling operations that can succeed with [T] or fail with [AppFailure].
@immutable
sealed class AppResult<T> {
  const AppResult();

  /// Creates a successful result holding [data].
  const factory AppResult.success(T data) = Success<T>;

  /// Creates a failed result holding [failure].
  const factory AppResult.failure(AppFailure failure) = Failure<T>;

  /// Returns true if this result represents a success.
  bool get isSuccess => this is Success<T>;

  /// Returns true if this result represents a failure.
  bool get isFailure => this is Failure<T>;

  /// Returns the underlying data if successful, or null if failed.
  T? get dataOrNull => switch (this) {
        Success(:final data) => data,
        Failure() => null,
      };

  /// Returns the underlying failure if failed, or null if successful.
  AppFailure? get failureOrNull => switch (this) {
        Success() => null,
        Failure(:final failure) => failure,
      };

  /// Unwraps the data or throws the failure.
  T getOrThrow() => switch (this) {
        Success(:final data) => data,
        Failure(:final failure) => throw failure,
      };

  /// Returns the data if successful, or [defaultValue] if failed.
  T getOrElse(T defaultValue) => switch (this) {
        Success(:final data) => data,
        Failure() => defaultValue,
      };

  /// Functional pattern matching over the success and failure states.
  R fold<R>(
    R Function(T data) onSuccess,
    R Function(AppFailure failure) onFailure,
  ) =>
      switch (this) {
        Success(:final data) => onSuccess(data),
        Failure(:final failure) => onFailure(failure),
      };

  /// Transforms the success value [T] into [R].
  AppResult<R> map<R>(R Function(T data) transform) => switch (this) {
        Success(:final data) => AppResult.success(transform(data)),
        Failure(:final failure) => AppResult.failure(failure),
      };

  /// Flat-maps this result into another [AppResult].
  AppResult<R> flatMap<R>(AppResult<R> Function(T data) transform) => switch (this) {
        Success(:final data) => transform(data),
        Failure(:final failure) => AppResult.failure(failure),
      };
}

/// Successful branch of [AppResult].
final class Success<T> extends AppResult<T> {
  const Success(this.data);

  final T data;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is Success<T> && other.data == data;

  @override
  int get hashCode => data.hashCode;

  @override
  String toString() => 'Success($data)';
}

/// Failed branch of [AppResult].
final class Failure<T> extends AppResult<T> {
  const Failure(this.failure);

  final AppFailure failure;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Failure<T> && other.failure == failure;

  @override
  int get hashCode => failure.hashCode;

  @override
  String toString() => 'Failure($failure)';
}
