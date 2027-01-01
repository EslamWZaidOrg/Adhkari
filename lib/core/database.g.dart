// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $SessionsTable extends Sessions with TableInfo<$SessionsTable, Session> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<String> day = GeneratedColumn<String>(
    'day',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _currentIdMeta = const VerificationMeta(
    'currentId',
  );
  @override
  late final GeneratedColumn<String> currentId = GeneratedColumn<String>(
    'current_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _minutesMeta = const VerificationMeta(
    'minutes',
  );
  @override
  late final GeneratedColumn<int> minutes = GeneratedColumn<int>(
    'minutes',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _selectedIdsMeta = const VerificationMeta(
    'selectedIds',
  );
  @override
  late final GeneratedColumn<String> selectedIds = GeneratedColumn<String>(
    'selected_ids',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _completedAtMeta = const VerificationMeta(
    'completedAt',
  );
  @override
  late final GeneratedColumn<DateTime> completedAt = GeneratedColumn<DateTime>(
    'completed_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    day,
    kind,
    currentId,
    minutes,
    selectedIds,
    completedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sessions';
  @override
  VerificationContext validateIntegrity(
    Insertable<Session> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('day')) {
      context.handle(
        _dayMeta,
        day.isAcceptableOrUnknown(data['day']!, _dayMeta),
      );
    } else if (isInserting) {
      context.missing(_dayMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('current_id')) {
      context.handle(
        _currentIdMeta,
        currentId.isAcceptableOrUnknown(data['current_id']!, _currentIdMeta),
      );
    }
    if (data.containsKey('minutes')) {
      context.handle(
        _minutesMeta,
        minutes.isAcceptableOrUnknown(data['minutes']!, _minutesMeta),
      );
    }
    if (data.containsKey('selected_ids')) {
      context.handle(
        _selectedIdsMeta,
        selectedIds.isAcceptableOrUnknown(
          data['selected_ids']!,
          _selectedIdsMeta,
        ),
      );
    }
    if (data.containsKey('completed_at')) {
      context.handle(
        _completedAtMeta,
        completedAt.isAcceptableOrUnknown(
          data['completed_at']!,
          _completedAtMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {day, kind};
  @override
  Session map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Session(
      day: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}day'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      currentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}current_id'],
      ),
      minutes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}minutes'],
      ),
      selectedIds: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}selected_ids'],
      ),
      completedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}completed_at'],
      ),
    );
  }

  @override
  $SessionsTable createAlias(String alias) {
    return $SessionsTable(attachedDatabase, alias);
  }
}

class Session extends DataClass implements Insertable<Session> {
  final String day;
  final String kind;
  final String? currentId;

  /// Chosen time limit in minutes. Null means the full wird.
  final int? minutes;

  /// Ids picked for the time limit, as a JSON list.
  final String? selectedIds;
  final DateTime? completedAt;
  const Session({
    required this.day,
    required this.kind,
    this.currentId,
    this.minutes,
    this.selectedIds,
    this.completedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['day'] = Variable<String>(day);
    map['kind'] = Variable<String>(kind);
    if (!nullToAbsent || currentId != null) {
      map['current_id'] = Variable<String>(currentId);
    }
    if (!nullToAbsent || minutes != null) {
      map['minutes'] = Variable<int>(minutes);
    }
    if (!nullToAbsent || selectedIds != null) {
      map['selected_ids'] = Variable<String>(selectedIds);
    }
    if (!nullToAbsent || completedAt != null) {
      map['completed_at'] = Variable<DateTime>(completedAt);
    }
    return map;
  }

  SessionsCompanion toCompanion(bool nullToAbsent) {
    return SessionsCompanion(
      day: Value(day),
      kind: Value(kind),
      currentId: currentId == null && nullToAbsent
          ? const Value.absent()
          : Value(currentId),
      minutes: minutes == null && nullToAbsent
          ? const Value.absent()
          : Value(minutes),
      selectedIds: selectedIds == null && nullToAbsent
          ? const Value.absent()
          : Value(selectedIds),
      completedAt: completedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(completedAt),
    );
  }

  factory Session.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Session(
      day: serializer.fromJson<String>(json['day']),
      kind: serializer.fromJson<String>(json['kind']),
      currentId: serializer.fromJson<String?>(json['currentId']),
      minutes: serializer.fromJson<int?>(json['minutes']),
      selectedIds: serializer.fromJson<String?>(json['selectedIds']),
      completedAt: serializer.fromJson<DateTime?>(json['completedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'day': serializer.toJson<String>(day),
      'kind': serializer.toJson<String>(kind),
      'currentId': serializer.toJson<String?>(currentId),
      'minutes': serializer.toJson<int?>(minutes),
      'selectedIds': serializer.toJson<String?>(selectedIds),
      'completedAt': serializer.toJson<DateTime?>(completedAt),
    };
  }

  Session copyWith({
    String? day,
    String? kind,
    Value<String?> currentId = const Value.absent(),
    Value<int?> minutes = const Value.absent(),
    Value<String?> selectedIds = const Value.absent(),
    Value<DateTime?> completedAt = const Value.absent(),
  }) => Session(
    day: day ?? this.day,
    kind: kind ?? this.kind,
    currentId: currentId.present ? currentId.value : this.currentId,
    minutes: minutes.present ? minutes.value : this.minutes,
    selectedIds: selectedIds.present ? selectedIds.value : this.selectedIds,
    completedAt: completedAt.present ? completedAt.value : this.completedAt,
  );
  Session copyWithCompanion(SessionsCompanion data) {
    return Session(
      day: data.day.present ? data.day.value : this.day,
      kind: data.kind.present ? data.kind.value : this.kind,
      currentId: data.currentId.present ? data.currentId.value : this.currentId,
      minutes: data.minutes.present ? data.minutes.value : this.minutes,
      selectedIds: data.selectedIds.present
          ? data.selectedIds.value
          : this.selectedIds,
      completedAt: data.completedAt.present
          ? data.completedAt.value
          : this.completedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Session(')
          ..write('day: $day, ')
          ..write('kind: $kind, ')
          ..write('currentId: $currentId, ')
          ..write('minutes: $minutes, ')
          ..write('selectedIds: $selectedIds, ')
          ..write('completedAt: $completedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(day, kind, currentId, minutes, selectedIds, completedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Session &&
          other.day == this.day &&
          other.kind == this.kind &&
          other.currentId == this.currentId &&
          other.minutes == this.minutes &&
          other.selectedIds == this.selectedIds &&
          other.completedAt == this.completedAt);
}

class SessionsCompanion extends UpdateCompanion<Session> {
  final Value<String> day;
  final Value<String> kind;
  final Value<String?> currentId;
  final Value<int?> minutes;
  final Value<String?> selectedIds;
  final Value<DateTime?> completedAt;
  final Value<int> rowid;
  const SessionsCompanion({
    this.day = const Value.absent(),
    this.kind = const Value.absent(),
    this.currentId = const Value.absent(),
    this.minutes = const Value.absent(),
    this.selectedIds = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SessionsCompanion.insert({
    required String day,
    required String kind,
    this.currentId = const Value.absent(),
    this.minutes = const Value.absent(),
    this.selectedIds = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : day = Value(day),
       kind = Value(kind);
  static Insertable<Session> custom({
    Expression<String>? day,
    Expression<String>? kind,
    Expression<String>? currentId,
    Expression<int>? minutes,
    Expression<String>? selectedIds,
    Expression<DateTime>? completedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (day != null) 'day': day,
      if (kind != null) 'kind': kind,
      if (currentId != null) 'current_id': currentId,
      if (minutes != null) 'minutes': minutes,
      if (selectedIds != null) 'selected_ids': selectedIds,
      if (completedAt != null) 'completed_at': completedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SessionsCompanion copyWith({
    Value<String>? day,
    Value<String>? kind,
    Value<String?>? currentId,
    Value<int?>? minutes,
    Value<String?>? selectedIds,
    Value<DateTime?>? completedAt,
    Value<int>? rowid,
  }) {
    return SessionsCompanion(
      day: day ?? this.day,
      kind: kind ?? this.kind,
      currentId: currentId ?? this.currentId,
      minutes: minutes ?? this.minutes,
      selectedIds: selectedIds ?? this.selectedIds,
      completedAt: completedAt ?? this.completedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (day.present) {
      map['day'] = Variable<String>(day.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (currentId.present) {
      map['current_id'] = Variable<String>(currentId.value);
    }
    if (minutes.present) {
      map['minutes'] = Variable<int>(minutes.value);
    }
    if (selectedIds.present) {
      map['selected_ids'] = Variable<String>(selectedIds.value);
    }
    if (completedAt.present) {
      map['completed_at'] = Variable<DateTime>(completedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SessionsCompanion(')
          ..write('day: $day, ')
          ..write('kind: $kind, ')
          ..write('currentId: $currentId, ')
          ..write('minutes: $minutes, ')
          ..write('selectedIds: $selectedIds, ')
          ..write('completedAt: $completedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CountsTable extends Counts with TableInfo<$CountsTable, Count> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CountsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<String> day = GeneratedColumn<String>(
    'day',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dhikrIdMeta = const VerificationMeta(
    'dhikrId',
  );
  @override
  late final GeneratedColumn<String> dhikrId = GeneratedColumn<String>(
    'dhikr_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _countMeta = const VerificationMeta('count');
  @override
  late final GeneratedColumn<int> count = GeneratedColumn<int>(
    'count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _skippedMeta = const VerificationMeta(
    'skipped',
  );
  @override
  late final GeneratedColumn<bool> skipped = GeneratedColumn<bool>(
    'skipped',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("skipped" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [day, kind, dhikrId, count, skipped];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'counts';
  @override
  VerificationContext validateIntegrity(
    Insertable<Count> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('day')) {
      context.handle(
        _dayMeta,
        day.isAcceptableOrUnknown(data['day']!, _dayMeta),
      );
    } else if (isInserting) {
      context.missing(_dayMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('dhikr_id')) {
      context.handle(
        _dhikrIdMeta,
        dhikrId.isAcceptableOrUnknown(data['dhikr_id']!, _dhikrIdMeta),
      );
    } else if (isInserting) {
      context.missing(_dhikrIdMeta);
    }
    if (data.containsKey('count')) {
      context.handle(
        _countMeta,
        count.isAcceptableOrUnknown(data['count']!, _countMeta),
      );
    } else if (isInserting) {
      context.missing(_countMeta);
    }
    if (data.containsKey('skipped')) {
      context.handle(
        _skippedMeta,
        skipped.isAcceptableOrUnknown(data['skipped']!, _skippedMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {day, kind, dhikrId};
  @override
  Count map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Count(
      day: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}day'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      dhikrId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dhikr_id'],
      )!,
      count: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}count'],
      )!,
      skipped: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}skipped'],
      )!,
    );
  }

  @override
  $CountsTable createAlias(String alias) {
    return $CountsTable(attachedDatabase, alias);
  }
}

class Count extends DataClass implements Insertable<Count> {
  final String day;
  final String kind;
  final String dhikrId;
  final int count;
  final bool skipped;
  const Count({
    required this.day,
    required this.kind,
    required this.dhikrId,
    required this.count,
    required this.skipped,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['day'] = Variable<String>(day);
    map['kind'] = Variable<String>(kind);
    map['dhikr_id'] = Variable<String>(dhikrId);
    map['count'] = Variable<int>(count);
    map['skipped'] = Variable<bool>(skipped);
    return map;
  }

  CountsCompanion toCompanion(bool nullToAbsent) {
    return CountsCompanion(
      day: Value(day),
      kind: Value(kind),
      dhikrId: Value(dhikrId),
      count: Value(count),
      skipped: Value(skipped),
    );
  }

  factory Count.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Count(
      day: serializer.fromJson<String>(json['day']),
      kind: serializer.fromJson<String>(json['kind']),
      dhikrId: serializer.fromJson<String>(json['dhikrId']),
      count: serializer.fromJson<int>(json['count']),
      skipped: serializer.fromJson<bool>(json['skipped']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'day': serializer.toJson<String>(day),
      'kind': serializer.toJson<String>(kind),
      'dhikrId': serializer.toJson<String>(dhikrId),
      'count': serializer.toJson<int>(count),
      'skipped': serializer.toJson<bool>(skipped),
    };
  }

  Count copyWith({
    String? day,
    String? kind,
    String? dhikrId,
    int? count,
    bool? skipped,
  }) => Count(
    day: day ?? this.day,
    kind: kind ?? this.kind,
    dhikrId: dhikrId ?? this.dhikrId,
    count: count ?? this.count,
    skipped: skipped ?? this.skipped,
  );
  Count copyWithCompanion(CountsCompanion data) {
    return Count(
      day: data.day.present ? data.day.value : this.day,
      kind: data.kind.present ? data.kind.value : this.kind,
      dhikrId: data.dhikrId.present ? data.dhikrId.value : this.dhikrId,
      count: data.count.present ? data.count.value : this.count,
      skipped: data.skipped.present ? data.skipped.value : this.skipped,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Count(')
          ..write('day: $day, ')
          ..write('kind: $kind, ')
          ..write('dhikrId: $dhikrId, ')
          ..write('count: $count, ')
          ..write('skipped: $skipped')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(day, kind, dhikrId, count, skipped);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Count &&
          other.day == this.day &&
          other.kind == this.kind &&
          other.dhikrId == this.dhikrId &&
          other.count == this.count &&
          other.skipped == this.skipped);
}

class CountsCompanion extends UpdateCompanion<Count> {
  final Value<String> day;
  final Value<String> kind;
  final Value<String> dhikrId;
  final Value<int> count;
  final Value<bool> skipped;
  final Value<int> rowid;
  const CountsCompanion({
    this.day = const Value.absent(),
    this.kind = const Value.absent(),
    this.dhikrId = const Value.absent(),
    this.count = const Value.absent(),
    this.skipped = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CountsCompanion.insert({
    required String day,
    required String kind,
    required String dhikrId,
    required int count,
    this.skipped = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : day = Value(day),
       kind = Value(kind),
       dhikrId = Value(dhikrId),
       count = Value(count);
  static Insertable<Count> custom({
    Expression<String>? day,
    Expression<String>? kind,
    Expression<String>? dhikrId,
    Expression<int>? count,
    Expression<bool>? skipped,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (day != null) 'day': day,
      if (kind != null) 'kind': kind,
      if (dhikrId != null) 'dhikr_id': dhikrId,
      if (count != null) 'count': count,
      if (skipped != null) 'skipped': skipped,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CountsCompanion copyWith({
    Value<String>? day,
    Value<String>? kind,
    Value<String>? dhikrId,
    Value<int>? count,
    Value<bool>? skipped,
    Value<int>? rowid,
  }) {
    return CountsCompanion(
      day: day ?? this.day,
      kind: kind ?? this.kind,
      dhikrId: dhikrId ?? this.dhikrId,
      count: count ?? this.count,
      skipped: skipped ?? this.skipped,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (day.present) {
      map['day'] = Variable<String>(day.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (dhikrId.present) {
      map['dhikr_id'] = Variable<String>(dhikrId.value);
    }
    if (count.present) {
      map['count'] = Variable<int>(count.value);
    }
    if (skipped.present) {
      map['skipped'] = Variable<bool>(skipped.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CountsCompanion(')
          ..write('day: $day, ')
          ..write('kind: $kind, ')
          ..write('dhikrId: $dhikrId, ')
          ..write('count: $count, ')
          ..write('skipped: $skipped, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FavoritesTable extends Favorites
    with TableInfo<$FavoritesTable, Favorite> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FavoritesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _dhikrIdMeta = const VerificationMeta(
    'dhikrId',
  );
  @override
  late final GeneratedColumn<String> dhikrId = GeneratedColumn<String>(
    'dhikr_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _addedAtMeta = const VerificationMeta(
    'addedAt',
  );
  @override
  late final GeneratedColumn<DateTime> addedAt = GeneratedColumn<DateTime>(
    'added_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [dhikrId, addedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'favorites';
  @override
  VerificationContext validateIntegrity(
    Insertable<Favorite> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('dhikr_id')) {
      context.handle(
        _dhikrIdMeta,
        dhikrId.isAcceptableOrUnknown(data['dhikr_id']!, _dhikrIdMeta),
      );
    } else if (isInserting) {
      context.missing(_dhikrIdMeta);
    }
    if (data.containsKey('added_at')) {
      context.handle(
        _addedAtMeta,
        addedAt.isAcceptableOrUnknown(data['added_at']!, _addedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_addedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {dhikrId};
  @override
  Favorite map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Favorite(
      dhikrId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dhikr_id'],
      )!,
      addedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}added_at'],
      )!,
    );
  }

  @override
  $FavoritesTable createAlias(String alias) {
    return $FavoritesTable(attachedDatabase, alias);
  }
}

class Favorite extends DataClass implements Insertable<Favorite> {
  final String dhikrId;
  final DateTime addedAt;
  const Favorite({required this.dhikrId, required this.addedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['dhikr_id'] = Variable<String>(dhikrId);
    map['added_at'] = Variable<DateTime>(addedAt);
    return map;
  }

  FavoritesCompanion toCompanion(bool nullToAbsent) {
    return FavoritesCompanion(dhikrId: Value(dhikrId), addedAt: Value(addedAt));
  }

  factory Favorite.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Favorite(
      dhikrId: serializer.fromJson<String>(json['dhikrId']),
      addedAt: serializer.fromJson<DateTime>(json['addedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'dhikrId': serializer.toJson<String>(dhikrId),
      'addedAt': serializer.toJson<DateTime>(addedAt),
    };
  }

  Favorite copyWith({String? dhikrId, DateTime? addedAt}) => Favorite(
    dhikrId: dhikrId ?? this.dhikrId,
    addedAt: addedAt ?? this.addedAt,
  );
  Favorite copyWithCompanion(FavoritesCompanion data) {
    return Favorite(
      dhikrId: data.dhikrId.present ? data.dhikrId.value : this.dhikrId,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Favorite(')
          ..write('dhikrId: $dhikrId, ')
          ..write('addedAt: $addedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(dhikrId, addedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Favorite &&
          other.dhikrId == this.dhikrId &&
          other.addedAt == this.addedAt);
}

class FavoritesCompanion extends UpdateCompanion<Favorite> {
  final Value<String> dhikrId;
  final Value<DateTime> addedAt;
  final Value<int> rowid;
  const FavoritesCompanion({
    this.dhikrId = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FavoritesCompanion.insert({
    required String dhikrId,
    required DateTime addedAt,
    this.rowid = const Value.absent(),
  }) : dhikrId = Value(dhikrId),
       addedAt = Value(addedAt);
  static Insertable<Favorite> custom({
    Expression<String>? dhikrId,
    Expression<DateTime>? addedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (dhikrId != null) 'dhikr_id': dhikrId,
      if (addedAt != null) 'added_at': addedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FavoritesCompanion copyWith({
    Value<String>? dhikrId,
    Value<DateTime>? addedAt,
    Value<int>? rowid,
  }) {
    return FavoritesCompanion(
      dhikrId: dhikrId ?? this.dhikrId,
      addedAt: addedAt ?? this.addedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (dhikrId.present) {
      map['dhikr_id'] = Variable<String>(dhikrId.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<DateTime>(addedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FavoritesCompanion(')
          ..write('dhikrId: $dhikrId, ')
          ..write('addedAt: $addedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MemoCardsTable extends MemoCards
    with TableInfo<$MemoCardsTable, MemoCard> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MemoCardsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _dhikrIdMeta = const VerificationMeta(
    'dhikrId',
  );
  @override
  late final GeneratedColumn<String> dhikrId = GeneratedColumn<String>(
    'dhikr_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _stepMeta = const VerificationMeta('step');
  @override
  late final GeneratedColumn<int> step = GeneratedColumn<int>(
    'step',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _dueDayMeta = const VerificationMeta('dueDay');
  @override
  late final GeneratedColumn<String> dueDay = GeneratedColumn<String>(
    'due_day',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [dhikrId, step, dueDay];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'memo_cards';
  @override
  VerificationContext validateIntegrity(
    Insertable<MemoCard> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('dhikr_id')) {
      context.handle(
        _dhikrIdMeta,
        dhikrId.isAcceptableOrUnknown(data['dhikr_id']!, _dhikrIdMeta),
      );
    } else if (isInserting) {
      context.missing(_dhikrIdMeta);
    }
    if (data.containsKey('step')) {
      context.handle(
        _stepMeta,
        step.isAcceptableOrUnknown(data['step']!, _stepMeta),
      );
    }
    if (data.containsKey('due_day')) {
      context.handle(
        _dueDayMeta,
        dueDay.isAcceptableOrUnknown(data['due_day']!, _dueDayMeta),
      );
    } else if (isInserting) {
      context.missing(_dueDayMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {dhikrId};
  @override
  MemoCard map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MemoCard(
      dhikrId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dhikr_id'],
      )!,
      step: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}step'],
      )!,
      dueDay: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}due_day'],
      )!,
    );
  }

  @override
  $MemoCardsTable createAlias(String alias) {
    return $MemoCardsTable(attachedDatabase, alias);
  }
}

class MemoCard extends DataClass implements Insertable<MemoCard> {
  final String dhikrId;

  /// Number of successful reviews in a row.
  final int step;
  final String dueDay;
  const MemoCard({
    required this.dhikrId,
    required this.step,
    required this.dueDay,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['dhikr_id'] = Variable<String>(dhikrId);
    map['step'] = Variable<int>(step);
    map['due_day'] = Variable<String>(dueDay);
    return map;
  }

  MemoCardsCompanion toCompanion(bool nullToAbsent) {
    return MemoCardsCompanion(
      dhikrId: Value(dhikrId),
      step: Value(step),
      dueDay: Value(dueDay),
    );
  }

  factory MemoCard.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MemoCard(
      dhikrId: serializer.fromJson<String>(json['dhikrId']),
      step: serializer.fromJson<int>(json['step']),
      dueDay: serializer.fromJson<String>(json['dueDay']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'dhikrId': serializer.toJson<String>(dhikrId),
      'step': serializer.toJson<int>(step),
      'dueDay': serializer.toJson<String>(dueDay),
    };
  }

  MemoCard copyWith({String? dhikrId, int? step, String? dueDay}) => MemoCard(
    dhikrId: dhikrId ?? this.dhikrId,
    step: step ?? this.step,
    dueDay: dueDay ?? this.dueDay,
  );
  MemoCard copyWithCompanion(MemoCardsCompanion data) {
    return MemoCard(
      dhikrId: data.dhikrId.present ? data.dhikrId.value : this.dhikrId,
      step: data.step.present ? data.step.value : this.step,
      dueDay: data.dueDay.present ? data.dueDay.value : this.dueDay,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MemoCard(')
          ..write('dhikrId: $dhikrId, ')
          ..write('step: $step, ')
          ..write('dueDay: $dueDay')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(dhikrId, step, dueDay);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MemoCard &&
          other.dhikrId == this.dhikrId &&
          other.step == this.step &&
          other.dueDay == this.dueDay);
}

class MemoCardsCompanion extends UpdateCompanion<MemoCard> {
  final Value<String> dhikrId;
  final Value<int> step;
  final Value<String> dueDay;
  final Value<int> rowid;
  const MemoCardsCompanion({
    this.dhikrId = const Value.absent(),
    this.step = const Value.absent(),
    this.dueDay = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MemoCardsCompanion.insert({
    required String dhikrId,
    this.step = const Value.absent(),
    required String dueDay,
    this.rowid = const Value.absent(),
  }) : dhikrId = Value(dhikrId),
       dueDay = Value(dueDay);
  static Insertable<MemoCard> custom({
    Expression<String>? dhikrId,
    Expression<int>? step,
    Expression<String>? dueDay,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (dhikrId != null) 'dhikr_id': dhikrId,
      if (step != null) 'step': step,
      if (dueDay != null) 'due_day': dueDay,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MemoCardsCompanion copyWith({
    Value<String>? dhikrId,
    Value<int>? step,
    Value<String>? dueDay,
    Value<int>? rowid,
  }) {
    return MemoCardsCompanion(
      dhikrId: dhikrId ?? this.dhikrId,
      step: step ?? this.step,
      dueDay: dueDay ?? this.dueDay,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (dhikrId.present) {
      map['dhikr_id'] = Variable<String>(dhikrId.value);
    }
    if (step.present) {
      map['step'] = Variable<int>(step.value);
    }
    if (dueDay.present) {
      map['due_day'] = Variable<String>(dueDay.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MemoCardsCompanion(')
          ..write('dhikrId: $dhikrId, ')
          ..write('step: $step, ')
          ..write('dueDay: $dueDay, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TasbihEntriesTable extends TasbihEntries
    with TableInfo<$TasbihEntriesTable, TasbihEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TasbihEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _finishedAtMeta = const VerificationMeta(
    'finishedAt',
  );
  @override
  late final GeneratedColumn<DateTime> finishedAt = GeneratedColumn<DateTime>(
    'finished_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _countMeta = const VerificationMeta('count');
  @override
  late final GeneratedColumn<int> count = GeneratedColumn<int>(
    'count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _targetMeta = const VerificationMeta('target');
  @override
  late final GeneratedColumn<int> target = GeneratedColumn<int>(
    'target',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [id, finishedAt, count, target];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'tasbih_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<TasbihEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('finished_at')) {
      context.handle(
        _finishedAtMeta,
        finishedAt.isAcceptableOrUnknown(data['finished_at']!, _finishedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_finishedAtMeta);
    }
    if (data.containsKey('count')) {
      context.handle(
        _countMeta,
        count.isAcceptableOrUnknown(data['count']!, _countMeta),
      );
    } else if (isInserting) {
      context.missing(_countMeta);
    }
    if (data.containsKey('target')) {
      context.handle(
        _targetMeta,
        target.isAcceptableOrUnknown(data['target']!, _targetMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TasbihEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TasbihEntry(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      finishedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}finished_at'],
      )!,
      count: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}count'],
      )!,
      target: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}target'],
      ),
    );
  }

  @override
  $TasbihEntriesTable createAlias(String alias) {
    return $TasbihEntriesTable(attachedDatabase, alias);
  }
}

class TasbihEntry extends DataClass implements Insertable<TasbihEntry> {
  final int id;
  final DateTime finishedAt;
  final int count;
  final int? target;
  const TasbihEntry({
    required this.id,
    required this.finishedAt,
    required this.count,
    this.target,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['finished_at'] = Variable<DateTime>(finishedAt);
    map['count'] = Variable<int>(count);
    if (!nullToAbsent || target != null) {
      map['target'] = Variable<int>(target);
    }
    return map;
  }

  TasbihEntriesCompanion toCompanion(bool nullToAbsent) {
    return TasbihEntriesCompanion(
      id: Value(id),
      finishedAt: Value(finishedAt),
      count: Value(count),
      target: target == null && nullToAbsent
          ? const Value.absent()
          : Value(target),
    );
  }

  factory TasbihEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TasbihEntry(
      id: serializer.fromJson<int>(json['id']),
      finishedAt: serializer.fromJson<DateTime>(json['finishedAt']),
      count: serializer.fromJson<int>(json['count']),
      target: serializer.fromJson<int?>(json['target']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'finishedAt': serializer.toJson<DateTime>(finishedAt),
      'count': serializer.toJson<int>(count),
      'target': serializer.toJson<int?>(target),
    };
  }

  TasbihEntry copyWith({
    int? id,
    DateTime? finishedAt,
    int? count,
    Value<int?> target = const Value.absent(),
  }) => TasbihEntry(
    id: id ?? this.id,
    finishedAt: finishedAt ?? this.finishedAt,
    count: count ?? this.count,
    target: target.present ? target.value : this.target,
  );
  TasbihEntry copyWithCompanion(TasbihEntriesCompanion data) {
    return TasbihEntry(
      id: data.id.present ? data.id.value : this.id,
      finishedAt: data.finishedAt.present
          ? data.finishedAt.value
          : this.finishedAt,
      count: data.count.present ? data.count.value : this.count,
      target: data.target.present ? data.target.value : this.target,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TasbihEntry(')
          ..write('id: $id, ')
          ..write('finishedAt: $finishedAt, ')
          ..write('count: $count, ')
          ..write('target: $target')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, finishedAt, count, target);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TasbihEntry &&
          other.id == this.id &&
          other.finishedAt == this.finishedAt &&
          other.count == this.count &&
          other.target == this.target);
}

class TasbihEntriesCompanion extends UpdateCompanion<TasbihEntry> {
  final Value<int> id;
  final Value<DateTime> finishedAt;
  final Value<int> count;
  final Value<int?> target;
  const TasbihEntriesCompanion({
    this.id = const Value.absent(),
    this.finishedAt = const Value.absent(),
    this.count = const Value.absent(),
    this.target = const Value.absent(),
  });
  TasbihEntriesCompanion.insert({
    this.id = const Value.absent(),
    required DateTime finishedAt,
    required int count,
    this.target = const Value.absent(),
  }) : finishedAt = Value(finishedAt),
       count = Value(count);
  static Insertable<TasbihEntry> custom({
    Expression<int>? id,
    Expression<DateTime>? finishedAt,
    Expression<int>? count,
    Expression<int>? target,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (finishedAt != null) 'finished_at': finishedAt,
      if (count != null) 'count': count,
      if (target != null) 'target': target,
    });
  }

  TasbihEntriesCompanion copyWith({
    Value<int>? id,
    Value<DateTime>? finishedAt,
    Value<int>? count,
    Value<int?>? target,
  }) {
    return TasbihEntriesCompanion(
      id: id ?? this.id,
      finishedAt: finishedAt ?? this.finishedAt,
      count: count ?? this.count,
      target: target ?? this.target,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (finishedAt.present) {
      map['finished_at'] = Variable<DateTime>(finishedAt.value);
    }
    if (count.present) {
      map['count'] = Variable<int>(count.value);
    }
    if (target.present) {
      map['target'] = Variable<int>(target.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TasbihEntriesCompanion(')
          ..write('id: $id, ')
          ..write('finishedAt: $finishedAt, ')
          ..write('count: $count, ')
          ..write('target: $target')
          ..write(')'))
        .toString();
  }
}

class $KeyValuesTable extends KeyValues
    with TableInfo<$KeyValuesTable, KeyValue> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $KeyValuesTable(this.attachedDatabase, [this._alias]);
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
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'key_values';
  @override
  VerificationContext validateIntegrity(
    Insertable<KeyValue> instance, {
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
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  KeyValue map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return KeyValue(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $KeyValuesTable createAlias(String alias) {
    return $KeyValuesTable(attachedDatabase, alias);
  }
}

class KeyValue extends DataClass implements Insertable<KeyValue> {
  final String key;
  final String value;
  const KeyValue({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  KeyValuesCompanion toCompanion(bool nullToAbsent) {
    return KeyValuesCompanion(key: Value(key), value: Value(value));
  }

  factory KeyValue.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return KeyValue(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  KeyValue copyWith({String? key, String? value}) =>
      KeyValue(key: key ?? this.key, value: value ?? this.value);
  KeyValue copyWithCompanion(KeyValuesCompanion data) {
    return KeyValue(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('KeyValue(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is KeyValue && other.key == this.key && other.value == this.value);
}

class KeyValuesCompanion extends UpdateCompanion<KeyValue> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const KeyValuesCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  KeyValuesCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<KeyValue> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  KeyValuesCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return KeyValuesCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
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
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('KeyValuesCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MyWirdItemsTable extends MyWirdItems
    with TableInfo<$MyWirdItemsTable, MyWirdItem> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MyWirdItemsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _wirdMeta = const VerificationMeta('wird');
  @override
  late final GeneratedColumn<int> wird = GeneratedColumn<int>(
    'wird',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dhikrIdMeta = const VerificationMeta(
    'dhikrId',
  );
  @override
  late final GeneratedColumn<String> dhikrId = GeneratedColumn<String>(
    'dhikr_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _timesMeta = const VerificationMeta('times');
  @override
  late final GeneratedColumn<int> times = GeneratedColumn<int>(
    'times',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [wird, dhikrId, position, times];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'my_wird_items';
  @override
  VerificationContext validateIntegrity(
    Insertable<MyWirdItem> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('wird')) {
      context.handle(
        _wirdMeta,
        wird.isAcceptableOrUnknown(data['wird']!, _wirdMeta),
      );
    } else if (isInserting) {
      context.missing(_wirdMeta);
    }
    if (data.containsKey('dhikr_id')) {
      context.handle(
        _dhikrIdMeta,
        dhikrId.isAcceptableOrUnknown(data['dhikr_id']!, _dhikrIdMeta),
      );
    } else if (isInserting) {
      context.missing(_dhikrIdMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('times')) {
      context.handle(
        _timesMeta,
        times.isAcceptableOrUnknown(data['times']!, _timesMeta),
      );
    } else if (isInserting) {
      context.missing(_timesMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {wird, dhikrId};
  @override
  MyWirdItem map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MyWirdItem(
      wird: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}wird'],
      )!,
      dhikrId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dhikr_id'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      times: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}times'],
      )!,
    );
  }

  @override
  $MyWirdItemsTable createAlias(String alias) {
    return $MyWirdItemsTable(attachedDatabase, alias);
  }
}

class MyWirdItem extends DataClass implements Insertable<MyWirdItem> {
  final int wird;
  final String dhikrId;
  final int position;

  /// How many times the user wants to say it.
  final int times;
  const MyWirdItem({
    required this.wird,
    required this.dhikrId,
    required this.position,
    required this.times,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['wird'] = Variable<int>(wird);
    map['dhikr_id'] = Variable<String>(dhikrId);
    map['position'] = Variable<int>(position);
    map['times'] = Variable<int>(times);
    return map;
  }

  MyWirdItemsCompanion toCompanion(bool nullToAbsent) {
    return MyWirdItemsCompanion(
      wird: Value(wird),
      dhikrId: Value(dhikrId),
      position: Value(position),
      times: Value(times),
    );
  }

  factory MyWirdItem.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MyWirdItem(
      wird: serializer.fromJson<int>(json['wird']),
      dhikrId: serializer.fromJson<String>(json['dhikrId']),
      position: serializer.fromJson<int>(json['position']),
      times: serializer.fromJson<int>(json['times']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'wird': serializer.toJson<int>(wird),
      'dhikrId': serializer.toJson<String>(dhikrId),
      'position': serializer.toJson<int>(position),
      'times': serializer.toJson<int>(times),
    };
  }

  MyWirdItem copyWith({
    int? wird,
    String? dhikrId,
    int? position,
    int? times,
  }) => MyWirdItem(
    wird: wird ?? this.wird,
    dhikrId: dhikrId ?? this.dhikrId,
    position: position ?? this.position,
    times: times ?? this.times,
  );
  MyWirdItem copyWithCompanion(MyWirdItemsCompanion data) {
    return MyWirdItem(
      wird: data.wird.present ? data.wird.value : this.wird,
      dhikrId: data.dhikrId.present ? data.dhikrId.value : this.dhikrId,
      position: data.position.present ? data.position.value : this.position,
      times: data.times.present ? data.times.value : this.times,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MyWirdItem(')
          ..write('wird: $wird, ')
          ..write('dhikrId: $dhikrId, ')
          ..write('position: $position, ')
          ..write('times: $times')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(wird, dhikrId, position, times);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MyWirdItem &&
          other.wird == this.wird &&
          other.dhikrId == this.dhikrId &&
          other.position == this.position &&
          other.times == this.times);
}

class MyWirdItemsCompanion extends UpdateCompanion<MyWirdItem> {
  final Value<int> wird;
  final Value<String> dhikrId;
  final Value<int> position;
  final Value<int> times;
  final Value<int> rowid;
  const MyWirdItemsCompanion({
    this.wird = const Value.absent(),
    this.dhikrId = const Value.absent(),
    this.position = const Value.absent(),
    this.times = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MyWirdItemsCompanion.insert({
    required int wird,
    required String dhikrId,
    required int position,
    required int times,
    this.rowid = const Value.absent(),
  }) : wird = Value(wird),
       dhikrId = Value(dhikrId),
       position = Value(position),
       times = Value(times);
  static Insertable<MyWirdItem> custom({
    Expression<int>? wird,
    Expression<String>? dhikrId,
    Expression<int>? position,
    Expression<int>? times,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (wird != null) 'wird': wird,
      if (dhikrId != null) 'dhikr_id': dhikrId,
      if (position != null) 'position': position,
      if (times != null) 'times': times,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MyWirdItemsCompanion copyWith({
    Value<int>? wird,
    Value<String>? dhikrId,
    Value<int>? position,
    Value<int>? times,
    Value<int>? rowid,
  }) {
    return MyWirdItemsCompanion(
      wird: wird ?? this.wird,
      dhikrId: dhikrId ?? this.dhikrId,
      position: position ?? this.position,
      times: times ?? this.times,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (wird.present) {
      map['wird'] = Variable<int>(wird.value);
    }
    if (dhikrId.present) {
      map['dhikr_id'] = Variable<String>(dhikrId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (times.present) {
      map['times'] = Variable<int>(times.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MyWirdItemsCompanion(')
          ..write('wird: $wird, ')
          ..write('dhikrId: $dhikrId, ')
          ..write('position: $position, ')
          ..write('times: $times, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MyWirdDaysTable extends MyWirdDays
    with TableInfo<$MyWirdDaysTable, MyWirdDay> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MyWirdDaysTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _wirdMeta = const VerificationMeta('wird');
  @override
  late final GeneratedColumn<int> wird = GeneratedColumn<int>(
    'wird',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<String> day = GeneratedColumn<String>(
    'day',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _currentIdMeta = const VerificationMeta(
    'currentId',
  );
  @override
  late final GeneratedColumn<String> currentId = GeneratedColumn<String>(
    'current_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _completedAtMeta = const VerificationMeta(
    'completedAt',
  );
  @override
  late final GeneratedColumn<DateTime> completedAt = GeneratedColumn<DateTime>(
    'completed_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [wird, day, currentId, completedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'my_wird_days';
  @override
  VerificationContext validateIntegrity(
    Insertable<MyWirdDay> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('wird')) {
      context.handle(
        _wirdMeta,
        wird.isAcceptableOrUnknown(data['wird']!, _wirdMeta),
      );
    } else if (isInserting) {
      context.missing(_wirdMeta);
    }
    if (data.containsKey('day')) {
      context.handle(
        _dayMeta,
        day.isAcceptableOrUnknown(data['day']!, _dayMeta),
      );
    } else if (isInserting) {
      context.missing(_dayMeta);
    }
    if (data.containsKey('current_id')) {
      context.handle(
        _currentIdMeta,
        currentId.isAcceptableOrUnknown(data['current_id']!, _currentIdMeta),
      );
    }
    if (data.containsKey('completed_at')) {
      context.handle(
        _completedAtMeta,
        completedAt.isAcceptableOrUnknown(
          data['completed_at']!,
          _completedAtMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {wird, day};
  @override
  MyWirdDay map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MyWirdDay(
      wird: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}wird'],
      )!,
      day: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}day'],
      )!,
      currentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}current_id'],
      ),
      completedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}completed_at'],
      ),
    );
  }

  @override
  $MyWirdDaysTable createAlias(String alias) {
    return $MyWirdDaysTable(attachedDatabase, alias);
  }
}

class MyWirdDay extends DataClass implements Insertable<MyWirdDay> {
  final int wird;
  final String day;
  final String? currentId;
  final DateTime? completedAt;
  const MyWirdDay({
    required this.wird,
    required this.day,
    this.currentId,
    this.completedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['wird'] = Variable<int>(wird);
    map['day'] = Variable<String>(day);
    if (!nullToAbsent || currentId != null) {
      map['current_id'] = Variable<String>(currentId);
    }
    if (!nullToAbsent || completedAt != null) {
      map['completed_at'] = Variable<DateTime>(completedAt);
    }
    return map;
  }

  MyWirdDaysCompanion toCompanion(bool nullToAbsent) {
    return MyWirdDaysCompanion(
      wird: Value(wird),
      day: Value(day),
      currentId: currentId == null && nullToAbsent
          ? const Value.absent()
          : Value(currentId),
      completedAt: completedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(completedAt),
    );
  }

  factory MyWirdDay.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MyWirdDay(
      wird: serializer.fromJson<int>(json['wird']),
      day: serializer.fromJson<String>(json['day']),
      currentId: serializer.fromJson<String?>(json['currentId']),
      completedAt: serializer.fromJson<DateTime?>(json['completedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'wird': serializer.toJson<int>(wird),
      'day': serializer.toJson<String>(day),
      'currentId': serializer.toJson<String?>(currentId),
      'completedAt': serializer.toJson<DateTime?>(completedAt),
    };
  }

  MyWirdDay copyWith({
    int? wird,
    String? day,
    Value<String?> currentId = const Value.absent(),
    Value<DateTime?> completedAt = const Value.absent(),
  }) => MyWirdDay(
    wird: wird ?? this.wird,
    day: day ?? this.day,
    currentId: currentId.present ? currentId.value : this.currentId,
    completedAt: completedAt.present ? completedAt.value : this.completedAt,
  );
  MyWirdDay copyWithCompanion(MyWirdDaysCompanion data) {
    return MyWirdDay(
      wird: data.wird.present ? data.wird.value : this.wird,
      day: data.day.present ? data.day.value : this.day,
      currentId: data.currentId.present ? data.currentId.value : this.currentId,
      completedAt: data.completedAt.present
          ? data.completedAt.value
          : this.completedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MyWirdDay(')
          ..write('wird: $wird, ')
          ..write('day: $day, ')
          ..write('currentId: $currentId, ')
          ..write('completedAt: $completedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(wird, day, currentId, completedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MyWirdDay &&
          other.wird == this.wird &&
          other.day == this.day &&
          other.currentId == this.currentId &&
          other.completedAt == this.completedAt);
}

class MyWirdDaysCompanion extends UpdateCompanion<MyWirdDay> {
  final Value<int> wird;
  final Value<String> day;
  final Value<String?> currentId;
  final Value<DateTime?> completedAt;
  final Value<int> rowid;
  const MyWirdDaysCompanion({
    this.wird = const Value.absent(),
    this.day = const Value.absent(),
    this.currentId = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MyWirdDaysCompanion.insert({
    required int wird,
    required String day,
    this.currentId = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : wird = Value(wird),
       day = Value(day);
  static Insertable<MyWirdDay> custom({
    Expression<int>? wird,
    Expression<String>? day,
    Expression<String>? currentId,
    Expression<DateTime>? completedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (wird != null) 'wird': wird,
      if (day != null) 'day': day,
      if (currentId != null) 'current_id': currentId,
      if (completedAt != null) 'completed_at': completedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MyWirdDaysCompanion copyWith({
    Value<int>? wird,
    Value<String>? day,
    Value<String?>? currentId,
    Value<DateTime?>? completedAt,
    Value<int>? rowid,
  }) {
    return MyWirdDaysCompanion(
      wird: wird ?? this.wird,
      day: day ?? this.day,
      currentId: currentId ?? this.currentId,
      completedAt: completedAt ?? this.completedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (wird.present) {
      map['wird'] = Variable<int>(wird.value);
    }
    if (day.present) {
      map['day'] = Variable<String>(day.value);
    }
    if (currentId.present) {
      map['current_id'] = Variable<String>(currentId.value);
    }
    if (completedAt.present) {
      map['completed_at'] = Variable<DateTime>(completedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MyWirdDaysCompanion(')
          ..write('wird: $wird, ')
          ..write('day: $day, ')
          ..write('currentId: $currentId, ')
          ..write('completedAt: $completedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MyWirdCountsTable extends MyWirdCounts
    with TableInfo<$MyWirdCountsTable, MyWirdCount> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MyWirdCountsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _wirdMeta = const VerificationMeta('wird');
  @override
  late final GeneratedColumn<int> wird = GeneratedColumn<int>(
    'wird',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<String> day = GeneratedColumn<String>(
    'day',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dhikrIdMeta = const VerificationMeta(
    'dhikrId',
  );
  @override
  late final GeneratedColumn<String> dhikrId = GeneratedColumn<String>(
    'dhikr_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _countMeta = const VerificationMeta('count');
  @override
  late final GeneratedColumn<int> count = GeneratedColumn<int>(
    'count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _skippedMeta = const VerificationMeta(
    'skipped',
  );
  @override
  late final GeneratedColumn<bool> skipped = GeneratedColumn<bool>(
    'skipped',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("skipped" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [wird, day, dhikrId, count, skipped];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'my_wird_counts';
  @override
  VerificationContext validateIntegrity(
    Insertable<MyWirdCount> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('wird')) {
      context.handle(
        _wirdMeta,
        wird.isAcceptableOrUnknown(data['wird']!, _wirdMeta),
      );
    } else if (isInserting) {
      context.missing(_wirdMeta);
    }
    if (data.containsKey('day')) {
      context.handle(
        _dayMeta,
        day.isAcceptableOrUnknown(data['day']!, _dayMeta),
      );
    } else if (isInserting) {
      context.missing(_dayMeta);
    }
    if (data.containsKey('dhikr_id')) {
      context.handle(
        _dhikrIdMeta,
        dhikrId.isAcceptableOrUnknown(data['dhikr_id']!, _dhikrIdMeta),
      );
    } else if (isInserting) {
      context.missing(_dhikrIdMeta);
    }
    if (data.containsKey('count')) {
      context.handle(
        _countMeta,
        count.isAcceptableOrUnknown(data['count']!, _countMeta),
      );
    } else if (isInserting) {
      context.missing(_countMeta);
    }
    if (data.containsKey('skipped')) {
      context.handle(
        _skippedMeta,
        skipped.isAcceptableOrUnknown(data['skipped']!, _skippedMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {wird, day, dhikrId};
  @override
  MyWirdCount map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MyWirdCount(
      wird: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}wird'],
      )!,
      day: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}day'],
      )!,
      dhikrId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dhikr_id'],
      )!,
      count: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}count'],
      )!,
      skipped: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}skipped'],
      )!,
    );
  }

  @override
  $MyWirdCountsTable createAlias(String alias) {
    return $MyWirdCountsTable(attachedDatabase, alias);
  }
}

class MyWirdCount extends DataClass implements Insertable<MyWirdCount> {
  final int wird;
  final String day;
  final String dhikrId;
  final int count;
  final bool skipped;
  const MyWirdCount({
    required this.wird,
    required this.day,
    required this.dhikrId,
    required this.count,
    required this.skipped,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['wird'] = Variable<int>(wird);
    map['day'] = Variable<String>(day);
    map['dhikr_id'] = Variable<String>(dhikrId);
    map['count'] = Variable<int>(count);
    map['skipped'] = Variable<bool>(skipped);
    return map;
  }

  MyWirdCountsCompanion toCompanion(bool nullToAbsent) {
    return MyWirdCountsCompanion(
      wird: Value(wird),
      day: Value(day),
      dhikrId: Value(dhikrId),
      count: Value(count),
      skipped: Value(skipped),
    );
  }

  factory MyWirdCount.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MyWirdCount(
      wird: serializer.fromJson<int>(json['wird']),
      day: serializer.fromJson<String>(json['day']),
      dhikrId: serializer.fromJson<String>(json['dhikrId']),
      count: serializer.fromJson<int>(json['count']),
      skipped: serializer.fromJson<bool>(json['skipped']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'wird': serializer.toJson<int>(wird),
      'day': serializer.toJson<String>(day),
      'dhikrId': serializer.toJson<String>(dhikrId),
      'count': serializer.toJson<int>(count),
      'skipped': serializer.toJson<bool>(skipped),
    };
  }

  MyWirdCount copyWith({
    int? wird,
    String? day,
    String? dhikrId,
    int? count,
    bool? skipped,
  }) => MyWirdCount(
    wird: wird ?? this.wird,
    day: day ?? this.day,
    dhikrId: dhikrId ?? this.dhikrId,
    count: count ?? this.count,
    skipped: skipped ?? this.skipped,
  );
  MyWirdCount copyWithCompanion(MyWirdCountsCompanion data) {
    return MyWirdCount(
      wird: data.wird.present ? data.wird.value : this.wird,
      day: data.day.present ? data.day.value : this.day,
      dhikrId: data.dhikrId.present ? data.dhikrId.value : this.dhikrId,
      count: data.count.present ? data.count.value : this.count,
      skipped: data.skipped.present ? data.skipped.value : this.skipped,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MyWirdCount(')
          ..write('wird: $wird, ')
          ..write('day: $day, ')
          ..write('dhikrId: $dhikrId, ')
          ..write('count: $count, ')
          ..write('skipped: $skipped')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(wird, day, dhikrId, count, skipped);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MyWirdCount &&
          other.wird == this.wird &&
          other.day == this.day &&
          other.dhikrId == this.dhikrId &&
          other.count == this.count &&
          other.skipped == this.skipped);
}

class MyWirdCountsCompanion extends UpdateCompanion<MyWirdCount> {
  final Value<int> wird;
  final Value<String> day;
  final Value<String> dhikrId;
  final Value<int> count;
  final Value<bool> skipped;
  final Value<int> rowid;
  const MyWirdCountsCompanion({
    this.wird = const Value.absent(),
    this.day = const Value.absent(),
    this.dhikrId = const Value.absent(),
    this.count = const Value.absent(),
    this.skipped = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MyWirdCountsCompanion.insert({
    required int wird,
    required String day,
    required String dhikrId,
    required int count,
    this.skipped = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : wird = Value(wird),
       day = Value(day),
       dhikrId = Value(dhikrId),
       count = Value(count);
  static Insertable<MyWirdCount> custom({
    Expression<int>? wird,
    Expression<String>? day,
    Expression<String>? dhikrId,
    Expression<int>? count,
    Expression<bool>? skipped,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (wird != null) 'wird': wird,
      if (day != null) 'day': day,
      if (dhikrId != null) 'dhikr_id': dhikrId,
      if (count != null) 'count': count,
      if (skipped != null) 'skipped': skipped,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MyWirdCountsCompanion copyWith({
    Value<int>? wird,
    Value<String>? day,
    Value<String>? dhikrId,
    Value<int>? count,
    Value<bool>? skipped,
    Value<int>? rowid,
  }) {
    return MyWirdCountsCompanion(
      wird: wird ?? this.wird,
      day: day ?? this.day,
      dhikrId: dhikrId ?? this.dhikrId,
      count: count ?? this.count,
      skipped: skipped ?? this.skipped,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (wird.present) {
      map['wird'] = Variable<int>(wird.value);
    }
    if (day.present) {
      map['day'] = Variable<String>(day.value);
    }
    if (dhikrId.present) {
      map['dhikr_id'] = Variable<String>(dhikrId.value);
    }
    if (count.present) {
      map['count'] = Variable<int>(count.value);
    }
    if (skipped.present) {
      map['skipped'] = Variable<bool>(skipped.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MyWirdCountsCompanion(')
          ..write('wird: $wird, ')
          ..write('day: $day, ')
          ..write('dhikrId: $dhikrId, ')
          ..write('count: $count, ')
          ..write('skipped: $skipped, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $QuranBookmarksTable extends QuranBookmarks
    with TableInfo<$QuranBookmarksTable, QuranBookmark> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $QuranBookmarksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _surahMeta = const VerificationMeta('surah');
  @override
  late final GeneratedColumn<int> surah = GeneratedColumn<int>(
    'surah',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ayahMeta = const VerificationMeta('ayah');
  @override
  late final GeneratedColumn<int> ayah = GeneratedColumn<int>(
    'ayah',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _colorMeta = const VerificationMeta('color');
  @override
  late final GeneratedColumn<int> color = GeneratedColumn<int>(
    'color',
    aliasedName,
    false,
    type: DriftSqlType.int,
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
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [surah, ayah, color, createdAt, note];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'quran_bookmarks';
  @override
  VerificationContext validateIntegrity(
    Insertable<QuranBookmark> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('surah')) {
      context.handle(
        _surahMeta,
        surah.isAcceptableOrUnknown(data['surah']!, _surahMeta),
      );
    } else if (isInserting) {
      context.missing(_surahMeta);
    }
    if (data.containsKey('ayah')) {
      context.handle(
        _ayahMeta,
        ayah.isAcceptableOrUnknown(data['ayah']!, _ayahMeta),
      );
    } else if (isInserting) {
      context.missing(_ayahMeta);
    }
    if (data.containsKey('color')) {
      context.handle(
        _colorMeta,
        color.isAcceptableOrUnknown(data['color']!, _colorMeta),
      );
    } else if (isInserting) {
      context.missing(_colorMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {surah, ayah};
  @override
  QuranBookmark map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return QuranBookmark(
      surah: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}surah'],
      )!,
      ayah: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ayah'],
      )!,
      color: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}color'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
    );
  }

  @override
  $QuranBookmarksTable createAlias(String alias) {
    return $QuranBookmarksTable(attachedDatabase, alias);
  }
}

class QuranBookmark extends DataClass implements Insertable<QuranBookmark> {
  final int surah;
  final int ayah;

  /// The index of the color in BookmarkColor.
  final int color;
  final DateTime createdAt;
  final String? note;
  const QuranBookmark({
    required this.surah,
    required this.ayah,
    required this.color,
    required this.createdAt,
    this.note,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['surah'] = Variable<int>(surah);
    map['ayah'] = Variable<int>(ayah);
    map['color'] = Variable<int>(color);
    map['created_at'] = Variable<DateTime>(createdAt);
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    return map;
  }

  QuranBookmarksCompanion toCompanion(bool nullToAbsent) {
    return QuranBookmarksCompanion(
      surah: Value(surah),
      ayah: Value(ayah),
      color: Value(color),
      createdAt: Value(createdAt),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
    );
  }

  factory QuranBookmark.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return QuranBookmark(
      surah: serializer.fromJson<int>(json['surah']),
      ayah: serializer.fromJson<int>(json['ayah']),
      color: serializer.fromJson<int>(json['color']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      note: serializer.fromJson<String?>(json['note']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'surah': serializer.toJson<int>(surah),
      'ayah': serializer.toJson<int>(ayah),
      'color': serializer.toJson<int>(color),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'note': serializer.toJson<String?>(note),
    };
  }

  QuranBookmark copyWith({
    int? surah,
    int? ayah,
    int? color,
    DateTime? createdAt,
    Value<String?> note = const Value.absent(),
  }) => QuranBookmark(
    surah: surah ?? this.surah,
    ayah: ayah ?? this.ayah,
    color: color ?? this.color,
    createdAt: createdAt ?? this.createdAt,
    note: note.present ? note.value : this.note,
  );
  QuranBookmark copyWithCompanion(QuranBookmarksCompanion data) {
    return QuranBookmark(
      surah: data.surah.present ? data.surah.value : this.surah,
      ayah: data.ayah.present ? data.ayah.value : this.ayah,
      color: data.color.present ? data.color.value : this.color,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      note: data.note.present ? data.note.value : this.note,
    );
  }

  @override
  String toString() {
    return (StringBuffer('QuranBookmark(')
          ..write('surah: $surah, ')
          ..write('ayah: $ayah, ')
          ..write('color: $color, ')
          ..write('createdAt: $createdAt, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(surah, ayah, color, createdAt, note);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is QuranBookmark &&
          other.surah == this.surah &&
          other.ayah == this.ayah &&
          other.color == this.color &&
          other.createdAt == this.createdAt &&
          other.note == this.note);
}

class QuranBookmarksCompanion extends UpdateCompanion<QuranBookmark> {
  final Value<int> surah;
  final Value<int> ayah;
  final Value<int> color;
  final Value<DateTime> createdAt;
  final Value<String?> note;
  final Value<int> rowid;
  const QuranBookmarksCompanion({
    this.surah = const Value.absent(),
    this.ayah = const Value.absent(),
    this.color = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  QuranBookmarksCompanion.insert({
    required int surah,
    required int ayah,
    required int color,
    required DateTime createdAt,
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : surah = Value(surah),
       ayah = Value(ayah),
       color = Value(color),
       createdAt = Value(createdAt);
  static Insertable<QuranBookmark> custom({
    Expression<int>? surah,
    Expression<int>? ayah,
    Expression<int>? color,
    Expression<DateTime>? createdAt,
    Expression<String>? note,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (surah != null) 'surah': surah,
      if (ayah != null) 'ayah': ayah,
      if (color != null) 'color': color,
      if (createdAt != null) 'created_at': createdAt,
      if (note != null) 'note': note,
      if (rowid != null) 'rowid': rowid,
    });
  }

  QuranBookmarksCompanion copyWith({
    Value<int>? surah,
    Value<int>? ayah,
    Value<int>? color,
    Value<DateTime>? createdAt,
    Value<String?>? note,
    Value<int>? rowid,
  }) {
    return QuranBookmarksCompanion(
      surah: surah ?? this.surah,
      ayah: ayah ?? this.ayah,
      color: color ?? this.color,
      createdAt: createdAt ?? this.createdAt,
      note: note ?? this.note,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (surah.present) {
      map['surah'] = Variable<int>(surah.value);
    }
    if (ayah.present) {
      map['ayah'] = Variable<int>(ayah.value);
    }
    if (color.present) {
      map['color'] = Variable<int>(color.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('QuranBookmarksCompanion(')
          ..write('surah: $surah, ')
          ..write('ayah: $ayah, ')
          ..write('color: $color, ')
          ..write('createdAt: $createdAt, ')
          ..write('note: $note, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $QuranReadingDaysTable extends QuranReadingDays
    with TableInfo<$QuranReadingDaysTable, QuranReadingDay> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $QuranReadingDaysTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<String> day = GeneratedColumn<String>(
    'day',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versesMeta = const VerificationMeta('verses');
  @override
  late final GeneratedColumn<int> verses = GeneratedColumn<int>(
    'verses',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fromIndexMeta = const VerificationMeta(
    'fromIndex',
  );
  @override
  late final GeneratedColumn<int> fromIndex = GeneratedColumn<int>(
    'from_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _toIndexMeta = const VerificationMeta(
    'toIndex',
  );
  @override
  late final GeneratedColumn<int> toIndex = GeneratedColumn<int>(
    'to_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [day, verses, fromIndex, toIndex];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'quran_reading_days';
  @override
  VerificationContext validateIntegrity(
    Insertable<QuranReadingDay> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('day')) {
      context.handle(
        _dayMeta,
        day.isAcceptableOrUnknown(data['day']!, _dayMeta),
      );
    } else if (isInserting) {
      context.missing(_dayMeta);
    }
    if (data.containsKey('verses')) {
      context.handle(
        _versesMeta,
        verses.isAcceptableOrUnknown(data['verses']!, _versesMeta),
      );
    } else if (isInserting) {
      context.missing(_versesMeta);
    }
    if (data.containsKey('from_index')) {
      context.handle(
        _fromIndexMeta,
        fromIndex.isAcceptableOrUnknown(data['from_index']!, _fromIndexMeta),
      );
    } else if (isInserting) {
      context.missing(_fromIndexMeta);
    }
    if (data.containsKey('to_index')) {
      context.handle(
        _toIndexMeta,
        toIndex.isAcceptableOrUnknown(data['to_index']!, _toIndexMeta),
      );
    } else if (isInserting) {
      context.missing(_toIndexMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {day};
  @override
  QuranReadingDay map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return QuranReadingDay(
      day: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}day'],
      )!,
      verses: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}verses'],
      )!,
      fromIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}from_index'],
      )!,
      toIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}to_index'],
      )!,
    );
  }

  @override
  $QuranReadingDaysTable createAlias(String alias) {
    return $QuranReadingDaysTable(attachedDatabase, alias);
  }
}

class QuranReadingDay extends DataClass implements Insertable<QuranReadingDay> {
  final String day;
  final int verses;

  /// The first verse of the first reading and the last one of the latest.
  final int fromIndex;
  final int toIndex;
  const QuranReadingDay({
    required this.day,
    required this.verses,
    required this.fromIndex,
    required this.toIndex,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['day'] = Variable<String>(day);
    map['verses'] = Variable<int>(verses);
    map['from_index'] = Variable<int>(fromIndex);
    map['to_index'] = Variable<int>(toIndex);
    return map;
  }

  QuranReadingDaysCompanion toCompanion(bool nullToAbsent) {
    return QuranReadingDaysCompanion(
      day: Value(day),
      verses: Value(verses),
      fromIndex: Value(fromIndex),
      toIndex: Value(toIndex),
    );
  }

  factory QuranReadingDay.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return QuranReadingDay(
      day: serializer.fromJson<String>(json['day']),
      verses: serializer.fromJson<int>(json['verses']),
      fromIndex: serializer.fromJson<int>(json['fromIndex']),
      toIndex: serializer.fromJson<int>(json['toIndex']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'day': serializer.toJson<String>(day),
      'verses': serializer.toJson<int>(verses),
      'fromIndex': serializer.toJson<int>(fromIndex),
      'toIndex': serializer.toJson<int>(toIndex),
    };
  }

  QuranReadingDay copyWith({
    String? day,
    int? verses,
    int? fromIndex,
    int? toIndex,
  }) => QuranReadingDay(
    day: day ?? this.day,
    verses: verses ?? this.verses,
    fromIndex: fromIndex ?? this.fromIndex,
    toIndex: toIndex ?? this.toIndex,
  );
  QuranReadingDay copyWithCompanion(QuranReadingDaysCompanion data) {
    return QuranReadingDay(
      day: data.day.present ? data.day.value : this.day,
      verses: data.verses.present ? data.verses.value : this.verses,
      fromIndex: data.fromIndex.present ? data.fromIndex.value : this.fromIndex,
      toIndex: data.toIndex.present ? data.toIndex.value : this.toIndex,
    );
  }

  @override
  String toString() {
    return (StringBuffer('QuranReadingDay(')
          ..write('day: $day, ')
          ..write('verses: $verses, ')
          ..write('fromIndex: $fromIndex, ')
          ..write('toIndex: $toIndex')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(day, verses, fromIndex, toIndex);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is QuranReadingDay &&
          other.day == this.day &&
          other.verses == this.verses &&
          other.fromIndex == this.fromIndex &&
          other.toIndex == this.toIndex);
}

class QuranReadingDaysCompanion extends UpdateCompanion<QuranReadingDay> {
  final Value<String> day;
  final Value<int> verses;
  final Value<int> fromIndex;
  final Value<int> toIndex;
  final Value<int> rowid;
  const QuranReadingDaysCompanion({
    this.day = const Value.absent(),
    this.verses = const Value.absent(),
    this.fromIndex = const Value.absent(),
    this.toIndex = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  QuranReadingDaysCompanion.insert({
    required String day,
    required int verses,
    required int fromIndex,
    required int toIndex,
    this.rowid = const Value.absent(),
  }) : day = Value(day),
       verses = Value(verses),
       fromIndex = Value(fromIndex),
       toIndex = Value(toIndex);
  static Insertable<QuranReadingDay> custom({
    Expression<String>? day,
    Expression<int>? verses,
    Expression<int>? fromIndex,
    Expression<int>? toIndex,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (day != null) 'day': day,
      if (verses != null) 'verses': verses,
      if (fromIndex != null) 'from_index': fromIndex,
      if (toIndex != null) 'to_index': toIndex,
      if (rowid != null) 'rowid': rowid,
    });
  }

  QuranReadingDaysCompanion copyWith({
    Value<String>? day,
    Value<int>? verses,
    Value<int>? fromIndex,
    Value<int>? toIndex,
    Value<int>? rowid,
  }) {
    return QuranReadingDaysCompanion(
      day: day ?? this.day,
      verses: verses ?? this.verses,
      fromIndex: fromIndex ?? this.fromIndex,
      toIndex: toIndex ?? this.toIndex,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (day.present) {
      map['day'] = Variable<String>(day.value);
    }
    if (verses.present) {
      map['verses'] = Variable<int>(verses.value);
    }
    if (fromIndex.present) {
      map['from_index'] = Variable<int>(fromIndex.value);
    }
    if (toIndex.present) {
      map['to_index'] = Variable<int>(toIndex.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('QuranReadingDaysCompanion(')
          ..write('day: $day, ')
          ..write('verses: $verses, ')
          ..write('fromIndex: $fromIndex, ')
          ..write('toIndex: $toIndex, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $KhatmasTable extends Khatmas with TableInfo<$KhatmasTable, Khatma> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $KhatmasTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startDayMeta = const VerificationMeta(
    'startDay',
  );
  @override
  late final GeneratedColumn<String> startDay = GeneratedColumn<String>(
    'start_day',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endDayMeta = const VerificationMeta('endDay');
  @override
  late final GeneratedColumn<String> endDay = GeneratedColumn<String>(
    'end_day',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _minutesPerDayMeta = const VerificationMeta(
    'minutesPerDay',
  );
  @override
  late final GeneratedColumn<int> minutesPerDay = GeneratedColumn<int>(
    'minutes_per_day',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fromIndexMeta = const VerificationMeta(
    'fromIndex',
  );
  @override
  late final GeneratedColumn<int> fromIndex = GeneratedColumn<int>(
    'from_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _toIndexMeta = const VerificationMeta(
    'toIndex',
  );
  @override
  late final GeneratedColumn<int> toIndex = GeneratedColumn<int>(
    'to_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _reachedIndexMeta = const VerificationMeta(
    'reachedIndex',
  );
  @override
  late final GeneratedColumn<int> reachedIndex = GeneratedColumn<int>(
    'reached_index',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _finishedAtMeta = const VerificationMeta(
    'finishedAt',
  );
  @override
  late final GeneratedColumn<DateTime> finishedAt = GeneratedColumn<DateTime>(
    'finished_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sharedMeta = const VerificationMeta('shared');
  @override
  late final GeneratedColumn<bool> shared = GeneratedColumn<bool>(
    'shared',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("shared" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _shareIdMeta = const VerificationMeta(
    'shareId',
  );
  @override
  late final GeneratedColumn<String> shareId = GeneratedColumn<String>(
    'share_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _partMeta = const VerificationMeta('part');
  @override
  late final GeneratedColumn<int> part = GeneratedColumn<int>(
    'part',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _partsMeta = const VerificationMeta('parts');
  @override
  late final GeneratedColumn<int> parts = GeneratedColumn<int>(
    'parts',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pausedDayMeta = const VerificationMeta(
    'pausedDay',
  );
  @override
  late final GeneratedColumn<String> pausedDay = GeneratedColumn<String>(
    'paused_day',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _progressDayMeta = const VerificationMeta(
    'progressDay',
  );
  @override
  late final GeneratedColumn<String> progressDay = GeneratedColumn<String>(
    'progress_day',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dayStartMeta = const VerificationMeta(
    'dayStart',
  );
  @override
  late final GeneratedColumn<int> dayStart = GeneratedColumn<int>(
    'day_start',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    startDay,
    endDay,
    minutesPerDay,
    fromIndex,
    toIndex,
    reachedIndex,
    finishedAt,
    shared,
    shareId,
    part,
    parts,
    pausedDay,
    progressDay,
    dayStart,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'khatmas';
  @override
  VerificationContext validateIntegrity(
    Insertable<Khatma> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('start_day')) {
      context.handle(
        _startDayMeta,
        startDay.isAcceptableOrUnknown(data['start_day']!, _startDayMeta),
      );
    } else if (isInserting) {
      context.missing(_startDayMeta);
    }
    if (data.containsKey('end_day')) {
      context.handle(
        _endDayMeta,
        endDay.isAcceptableOrUnknown(data['end_day']!, _endDayMeta),
      );
    }
    if (data.containsKey('minutes_per_day')) {
      context.handle(
        _minutesPerDayMeta,
        minutesPerDay.isAcceptableOrUnknown(
          data['minutes_per_day']!,
          _minutesPerDayMeta,
        ),
      );
    }
    if (data.containsKey('from_index')) {
      context.handle(
        _fromIndexMeta,
        fromIndex.isAcceptableOrUnknown(data['from_index']!, _fromIndexMeta),
      );
    } else if (isInserting) {
      context.missing(_fromIndexMeta);
    }
    if (data.containsKey('to_index')) {
      context.handle(
        _toIndexMeta,
        toIndex.isAcceptableOrUnknown(data['to_index']!, _toIndexMeta),
      );
    } else if (isInserting) {
      context.missing(_toIndexMeta);
    }
    if (data.containsKey('reached_index')) {
      context.handle(
        _reachedIndexMeta,
        reachedIndex.isAcceptableOrUnknown(
          data['reached_index']!,
          _reachedIndexMeta,
        ),
      );
    }
    if (data.containsKey('finished_at')) {
      context.handle(
        _finishedAtMeta,
        finishedAt.isAcceptableOrUnknown(data['finished_at']!, _finishedAtMeta),
      );
    }
    if (data.containsKey('shared')) {
      context.handle(
        _sharedMeta,
        shared.isAcceptableOrUnknown(data['shared']!, _sharedMeta),
      );
    }
    if (data.containsKey('share_id')) {
      context.handle(
        _shareIdMeta,
        shareId.isAcceptableOrUnknown(data['share_id']!, _shareIdMeta),
      );
    }
    if (data.containsKey('part')) {
      context.handle(
        _partMeta,
        part.isAcceptableOrUnknown(data['part']!, _partMeta),
      );
    }
    if (data.containsKey('parts')) {
      context.handle(
        _partsMeta,
        parts.isAcceptableOrUnknown(data['parts']!, _partsMeta),
      );
    }
    if (data.containsKey('paused_day')) {
      context.handle(
        _pausedDayMeta,
        pausedDay.isAcceptableOrUnknown(data['paused_day']!, _pausedDayMeta),
      );
    }
    if (data.containsKey('progress_day')) {
      context.handle(
        _progressDayMeta,
        progressDay.isAcceptableOrUnknown(
          data['progress_day']!,
          _progressDayMeta,
        ),
      );
    }
    if (data.containsKey('day_start')) {
      context.handle(
        _dayStartMeta,
        dayStart.isAcceptableOrUnknown(data['day_start']!, _dayStartMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Khatma map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Khatma(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      startDay: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}start_day'],
      )!,
      endDay: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}end_day'],
      ),
      minutesPerDay: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}minutes_per_day'],
      ),
      fromIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}from_index'],
      )!,
      toIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}to_index'],
      )!,
      reachedIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}reached_index'],
      ),
      finishedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}finished_at'],
      ),
      shared: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}shared'],
      )!,
      shareId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}share_id'],
      ),
      part: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}part'],
      ),
      parts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}parts'],
      ),
      pausedDay: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}paused_day'],
      ),
      progressDay: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}progress_day'],
      ),
      dayStart: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}day_start'],
      ),
    );
  }

  @override
  $KhatmasTable createAlias(String alias) {
    return $KhatmasTable(attachedDatabase, alias);
  }
}

class Khatma extends DataClass implements Insertable<Khatma> {
  final int id;
  final String name;
  final String startDay;

  /// A plan ends on a day or takes some minutes a day: one of the two is set.
  final String? endDay;
  final int? minutesPerDay;
  final int fromIndex;
  final int toIndex;

  /// The last verse read. Null before the first.
  final int? reachedIndex;
  final DateTime? finishedAt;

  /// A family khatma: the user reads [part] of [parts], from 1, of the khatma
  /// known by [shareId] on every phone that takes part.
  final bool shared;
  final String? shareId;
  final int? part;
  final int? parts;

  /// The day the plan was paused, while it is.
  final String? pausedDay;

  /// The last day on which it moved, and the first verse that was not read
  /// when that day began.
  final String? progressDay;
  final int? dayStart;
  const Khatma({
    required this.id,
    required this.name,
    required this.startDay,
    this.endDay,
    this.minutesPerDay,
    required this.fromIndex,
    required this.toIndex,
    this.reachedIndex,
    this.finishedAt,
    required this.shared,
    this.shareId,
    this.part,
    this.parts,
    this.pausedDay,
    this.progressDay,
    this.dayStart,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['start_day'] = Variable<String>(startDay);
    if (!nullToAbsent || endDay != null) {
      map['end_day'] = Variable<String>(endDay);
    }
    if (!nullToAbsent || minutesPerDay != null) {
      map['minutes_per_day'] = Variable<int>(minutesPerDay);
    }
    map['from_index'] = Variable<int>(fromIndex);
    map['to_index'] = Variable<int>(toIndex);
    if (!nullToAbsent || reachedIndex != null) {
      map['reached_index'] = Variable<int>(reachedIndex);
    }
    if (!nullToAbsent || finishedAt != null) {
      map['finished_at'] = Variable<DateTime>(finishedAt);
    }
    map['shared'] = Variable<bool>(shared);
    if (!nullToAbsent || shareId != null) {
      map['share_id'] = Variable<String>(shareId);
    }
    if (!nullToAbsent || part != null) {
      map['part'] = Variable<int>(part);
    }
    if (!nullToAbsent || parts != null) {
      map['parts'] = Variable<int>(parts);
    }
    if (!nullToAbsent || pausedDay != null) {
      map['paused_day'] = Variable<String>(pausedDay);
    }
    if (!nullToAbsent || progressDay != null) {
      map['progress_day'] = Variable<String>(progressDay);
    }
    if (!nullToAbsent || dayStart != null) {
      map['day_start'] = Variable<int>(dayStart);
    }
    return map;
  }

  KhatmasCompanion toCompanion(bool nullToAbsent) {
    return KhatmasCompanion(
      id: Value(id),
      name: Value(name),
      startDay: Value(startDay),
      endDay: endDay == null && nullToAbsent
          ? const Value.absent()
          : Value(endDay),
      minutesPerDay: minutesPerDay == null && nullToAbsent
          ? const Value.absent()
          : Value(minutesPerDay),
      fromIndex: Value(fromIndex),
      toIndex: Value(toIndex),
      reachedIndex: reachedIndex == null && nullToAbsent
          ? const Value.absent()
          : Value(reachedIndex),
      finishedAt: finishedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(finishedAt),
      shared: Value(shared),
      shareId: shareId == null && nullToAbsent
          ? const Value.absent()
          : Value(shareId),
      part: part == null && nullToAbsent ? const Value.absent() : Value(part),
      parts: parts == null && nullToAbsent
          ? const Value.absent()
          : Value(parts),
      pausedDay: pausedDay == null && nullToAbsent
          ? const Value.absent()
          : Value(pausedDay),
      progressDay: progressDay == null && nullToAbsent
          ? const Value.absent()
          : Value(progressDay),
      dayStart: dayStart == null && nullToAbsent
          ? const Value.absent()
          : Value(dayStart),
    );
  }

  factory Khatma.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Khatma(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      startDay: serializer.fromJson<String>(json['startDay']),
      endDay: serializer.fromJson<String?>(json['endDay']),
      minutesPerDay: serializer.fromJson<int?>(json['minutesPerDay']),
      fromIndex: serializer.fromJson<int>(json['fromIndex']),
      toIndex: serializer.fromJson<int>(json['toIndex']),
      reachedIndex: serializer.fromJson<int?>(json['reachedIndex']),
      finishedAt: serializer.fromJson<DateTime?>(json['finishedAt']),
      shared: serializer.fromJson<bool>(json['shared']),
      shareId: serializer.fromJson<String?>(json['shareId']),
      part: serializer.fromJson<int?>(json['part']),
      parts: serializer.fromJson<int?>(json['parts']),
      pausedDay: serializer.fromJson<String?>(json['pausedDay']),
      progressDay: serializer.fromJson<String?>(json['progressDay']),
      dayStart: serializer.fromJson<int?>(json['dayStart']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'startDay': serializer.toJson<String>(startDay),
      'endDay': serializer.toJson<String?>(endDay),
      'minutesPerDay': serializer.toJson<int?>(minutesPerDay),
      'fromIndex': serializer.toJson<int>(fromIndex),
      'toIndex': serializer.toJson<int>(toIndex),
      'reachedIndex': serializer.toJson<int?>(reachedIndex),
      'finishedAt': serializer.toJson<DateTime?>(finishedAt),
      'shared': serializer.toJson<bool>(shared),
      'shareId': serializer.toJson<String?>(shareId),
      'part': serializer.toJson<int?>(part),
      'parts': serializer.toJson<int?>(parts),
      'pausedDay': serializer.toJson<String?>(pausedDay),
      'progressDay': serializer.toJson<String?>(progressDay),
      'dayStart': serializer.toJson<int?>(dayStart),
    };
  }

  Khatma copyWith({
    int? id,
    String? name,
    String? startDay,
    Value<String?> endDay = const Value.absent(),
    Value<int?> minutesPerDay = const Value.absent(),
    int? fromIndex,
    int? toIndex,
    Value<int?> reachedIndex = const Value.absent(),
    Value<DateTime?> finishedAt = const Value.absent(),
    bool? shared,
    Value<String?> shareId = const Value.absent(),
    Value<int?> part = const Value.absent(),
    Value<int?> parts = const Value.absent(),
    Value<String?> pausedDay = const Value.absent(),
    Value<String?> progressDay = const Value.absent(),
    Value<int?> dayStart = const Value.absent(),
  }) => Khatma(
    id: id ?? this.id,
    name: name ?? this.name,
    startDay: startDay ?? this.startDay,
    endDay: endDay.present ? endDay.value : this.endDay,
    minutesPerDay: minutesPerDay.present
        ? minutesPerDay.value
        : this.minutesPerDay,
    fromIndex: fromIndex ?? this.fromIndex,
    toIndex: toIndex ?? this.toIndex,
    reachedIndex: reachedIndex.present ? reachedIndex.value : this.reachedIndex,
    finishedAt: finishedAt.present ? finishedAt.value : this.finishedAt,
    shared: shared ?? this.shared,
    shareId: shareId.present ? shareId.value : this.shareId,
    part: part.present ? part.value : this.part,
    parts: parts.present ? parts.value : this.parts,
    pausedDay: pausedDay.present ? pausedDay.value : this.pausedDay,
    progressDay: progressDay.present ? progressDay.value : this.progressDay,
    dayStart: dayStart.present ? dayStart.value : this.dayStart,
  );
  Khatma copyWithCompanion(KhatmasCompanion data) {
    return Khatma(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      startDay: data.startDay.present ? data.startDay.value : this.startDay,
      endDay: data.endDay.present ? data.endDay.value : this.endDay,
      minutesPerDay: data.minutesPerDay.present
          ? data.minutesPerDay.value
          : this.minutesPerDay,
      fromIndex: data.fromIndex.present ? data.fromIndex.value : this.fromIndex,
      toIndex: data.toIndex.present ? data.toIndex.value : this.toIndex,
      reachedIndex: data.reachedIndex.present
          ? data.reachedIndex.value
          : this.reachedIndex,
      finishedAt: data.finishedAt.present
          ? data.finishedAt.value
          : this.finishedAt,
      shared: data.shared.present ? data.shared.value : this.shared,
      shareId: data.shareId.present ? data.shareId.value : this.shareId,
      part: data.part.present ? data.part.value : this.part,
      parts: data.parts.present ? data.parts.value : this.parts,
      pausedDay: data.pausedDay.present ? data.pausedDay.value : this.pausedDay,
      progressDay: data.progressDay.present
          ? data.progressDay.value
          : this.progressDay,
      dayStart: data.dayStart.present ? data.dayStart.value : this.dayStart,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Khatma(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('startDay: $startDay, ')
          ..write('endDay: $endDay, ')
          ..write('minutesPerDay: $minutesPerDay, ')
          ..write('fromIndex: $fromIndex, ')
          ..write('toIndex: $toIndex, ')
          ..write('reachedIndex: $reachedIndex, ')
          ..write('finishedAt: $finishedAt, ')
          ..write('shared: $shared, ')
          ..write('shareId: $shareId, ')
          ..write('part: $part, ')
          ..write('parts: $parts, ')
          ..write('pausedDay: $pausedDay, ')
          ..write('progressDay: $progressDay, ')
          ..write('dayStart: $dayStart')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    startDay,
    endDay,
    minutesPerDay,
    fromIndex,
    toIndex,
    reachedIndex,
    finishedAt,
    shared,
    shareId,
    part,
    parts,
    pausedDay,
    progressDay,
    dayStart,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Khatma &&
          other.id == this.id &&
          other.name == this.name &&
          other.startDay == this.startDay &&
          other.endDay == this.endDay &&
          other.minutesPerDay == this.minutesPerDay &&
          other.fromIndex == this.fromIndex &&
          other.toIndex == this.toIndex &&
          other.reachedIndex == this.reachedIndex &&
          other.finishedAt == this.finishedAt &&
          other.shared == this.shared &&
          other.shareId == this.shareId &&
          other.part == this.part &&
          other.parts == this.parts &&
          other.pausedDay == this.pausedDay &&
          other.progressDay == this.progressDay &&
          other.dayStart == this.dayStart);
}

class KhatmasCompanion extends UpdateCompanion<Khatma> {
  final Value<int> id;
  final Value<String> name;
  final Value<String> startDay;
  final Value<String?> endDay;
  final Value<int?> minutesPerDay;
  final Value<int> fromIndex;
  final Value<int> toIndex;
  final Value<int?> reachedIndex;
  final Value<DateTime?> finishedAt;
  final Value<bool> shared;
  final Value<String?> shareId;
  final Value<int?> part;
  final Value<int?> parts;
  final Value<String?> pausedDay;
  final Value<String?> progressDay;
  final Value<int?> dayStart;
  const KhatmasCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.startDay = const Value.absent(),
    this.endDay = const Value.absent(),
    this.minutesPerDay = const Value.absent(),
    this.fromIndex = const Value.absent(),
    this.toIndex = const Value.absent(),
    this.reachedIndex = const Value.absent(),
    this.finishedAt = const Value.absent(),
    this.shared = const Value.absent(),
    this.shareId = const Value.absent(),
    this.part = const Value.absent(),
    this.parts = const Value.absent(),
    this.pausedDay = const Value.absent(),
    this.progressDay = const Value.absent(),
    this.dayStart = const Value.absent(),
  });
  KhatmasCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    required String startDay,
    this.endDay = const Value.absent(),
    this.minutesPerDay = const Value.absent(),
    required int fromIndex,
    required int toIndex,
    this.reachedIndex = const Value.absent(),
    this.finishedAt = const Value.absent(),
    this.shared = const Value.absent(),
    this.shareId = const Value.absent(),
    this.part = const Value.absent(),
    this.parts = const Value.absent(),
    this.pausedDay = const Value.absent(),
    this.progressDay = const Value.absent(),
    this.dayStart = const Value.absent(),
  }) : name = Value(name),
       startDay = Value(startDay),
       fromIndex = Value(fromIndex),
       toIndex = Value(toIndex);
  static Insertable<Khatma> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<String>? startDay,
    Expression<String>? endDay,
    Expression<int>? minutesPerDay,
    Expression<int>? fromIndex,
    Expression<int>? toIndex,
    Expression<int>? reachedIndex,
    Expression<DateTime>? finishedAt,
    Expression<bool>? shared,
    Expression<String>? shareId,
    Expression<int>? part,
    Expression<int>? parts,
    Expression<String>? pausedDay,
    Expression<String>? progressDay,
    Expression<int>? dayStart,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (startDay != null) 'start_day': startDay,
      if (endDay != null) 'end_day': endDay,
      if (minutesPerDay != null) 'minutes_per_day': minutesPerDay,
      if (fromIndex != null) 'from_index': fromIndex,
      if (toIndex != null) 'to_index': toIndex,
      if (reachedIndex != null) 'reached_index': reachedIndex,
      if (finishedAt != null) 'finished_at': finishedAt,
      if (shared != null) 'shared': shared,
      if (shareId != null) 'share_id': shareId,
      if (part != null) 'part': part,
      if (parts != null) 'parts': parts,
      if (pausedDay != null) 'paused_day': pausedDay,
      if (progressDay != null) 'progress_day': progressDay,
      if (dayStart != null) 'day_start': dayStart,
    });
  }

  KhatmasCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<String>? startDay,
    Value<String?>? endDay,
    Value<int?>? minutesPerDay,
    Value<int>? fromIndex,
    Value<int>? toIndex,
    Value<int?>? reachedIndex,
    Value<DateTime?>? finishedAt,
    Value<bool>? shared,
    Value<String?>? shareId,
    Value<int?>? part,
    Value<int?>? parts,
    Value<String?>? pausedDay,
    Value<String?>? progressDay,
    Value<int?>? dayStart,
  }) {
    return KhatmasCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      startDay: startDay ?? this.startDay,
      endDay: endDay ?? this.endDay,
      minutesPerDay: minutesPerDay ?? this.minutesPerDay,
      fromIndex: fromIndex ?? this.fromIndex,
      toIndex: toIndex ?? this.toIndex,
      reachedIndex: reachedIndex ?? this.reachedIndex,
      finishedAt: finishedAt ?? this.finishedAt,
      shared: shared ?? this.shared,
      shareId: shareId ?? this.shareId,
      part: part ?? this.part,
      parts: parts ?? this.parts,
      pausedDay: pausedDay ?? this.pausedDay,
      progressDay: progressDay ?? this.progressDay,
      dayStart: dayStart ?? this.dayStart,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (startDay.present) {
      map['start_day'] = Variable<String>(startDay.value);
    }
    if (endDay.present) {
      map['end_day'] = Variable<String>(endDay.value);
    }
    if (minutesPerDay.present) {
      map['minutes_per_day'] = Variable<int>(minutesPerDay.value);
    }
    if (fromIndex.present) {
      map['from_index'] = Variable<int>(fromIndex.value);
    }
    if (toIndex.present) {
      map['to_index'] = Variable<int>(toIndex.value);
    }
    if (reachedIndex.present) {
      map['reached_index'] = Variable<int>(reachedIndex.value);
    }
    if (finishedAt.present) {
      map['finished_at'] = Variable<DateTime>(finishedAt.value);
    }
    if (shared.present) {
      map['shared'] = Variable<bool>(shared.value);
    }
    if (shareId.present) {
      map['share_id'] = Variable<String>(shareId.value);
    }
    if (part.present) {
      map['part'] = Variable<int>(part.value);
    }
    if (parts.present) {
      map['parts'] = Variable<int>(parts.value);
    }
    if (pausedDay.present) {
      map['paused_day'] = Variable<String>(pausedDay.value);
    }
    if (progressDay.present) {
      map['progress_day'] = Variable<String>(progressDay.value);
    }
    if (dayStart.present) {
      map['day_start'] = Variable<int>(dayStart.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('KhatmasCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('startDay: $startDay, ')
          ..write('endDay: $endDay, ')
          ..write('minutesPerDay: $minutesPerDay, ')
          ..write('fromIndex: $fromIndex, ')
          ..write('toIndex: $toIndex, ')
          ..write('reachedIndex: $reachedIndex, ')
          ..write('finishedAt: $finishedAt, ')
          ..write('shared: $shared, ')
          ..write('shareId: $shareId, ')
          ..write('part: $part, ')
          ..write('parts: $parts, ')
          ..write('pausedDay: $pausedDay, ')
          ..write('progressDay: $progressDay, ')
          ..write('dayStart: $dayStart')
          ..write(')'))
        .toString();
  }
}

class $QuranMemoCardsTable extends QuranMemoCards
    with TableInfo<$QuranMemoCardsTable, QuranMemoCard> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $QuranMemoCardsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _surahMeta = const VerificationMeta('surah');
  @override
  late final GeneratedColumn<int> surah = GeneratedColumn<int>(
    'surah',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fromAyahMeta = const VerificationMeta(
    'fromAyah',
  );
  @override
  late final GeneratedColumn<int> fromAyah = GeneratedColumn<int>(
    'from_ayah',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _toAyahMeta = const VerificationMeta('toAyah');
  @override
  late final GeneratedColumn<int> toAyah = GeneratedColumn<int>(
    'to_ayah',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _stepMeta = const VerificationMeta('step');
  @override
  late final GeneratedColumn<int> step = GeneratedColumn<int>(
    'step',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _dueDayMeta = const VerificationMeta('dueDay');
  @override
  late final GeneratedColumn<String> dueDay = GeneratedColumn<String>(
    'due_day',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [surah, fromAyah, toAyah, step, dueDay];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'quran_memo_cards';
  @override
  VerificationContext validateIntegrity(
    Insertable<QuranMemoCard> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('surah')) {
      context.handle(
        _surahMeta,
        surah.isAcceptableOrUnknown(data['surah']!, _surahMeta),
      );
    } else if (isInserting) {
      context.missing(_surahMeta);
    }
    if (data.containsKey('from_ayah')) {
      context.handle(
        _fromAyahMeta,
        fromAyah.isAcceptableOrUnknown(data['from_ayah']!, _fromAyahMeta),
      );
    } else if (isInserting) {
      context.missing(_fromAyahMeta);
    }
    if (data.containsKey('to_ayah')) {
      context.handle(
        _toAyahMeta,
        toAyah.isAcceptableOrUnknown(data['to_ayah']!, _toAyahMeta),
      );
    } else if (isInserting) {
      context.missing(_toAyahMeta);
    }
    if (data.containsKey('step')) {
      context.handle(
        _stepMeta,
        step.isAcceptableOrUnknown(data['step']!, _stepMeta),
      );
    }
    if (data.containsKey('due_day')) {
      context.handle(
        _dueDayMeta,
        dueDay.isAcceptableOrUnknown(data['due_day']!, _dueDayMeta),
      );
    } else if (isInserting) {
      context.missing(_dueDayMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {surah, fromAyah, toAyah};
  @override
  QuranMemoCard map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return QuranMemoCard(
      surah: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}surah'],
      )!,
      fromAyah: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}from_ayah'],
      )!,
      toAyah: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}to_ayah'],
      )!,
      step: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}step'],
      )!,
      dueDay: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}due_day'],
      )!,
    );
  }

  @override
  $QuranMemoCardsTable createAlias(String alias) {
    return $QuranMemoCardsTable(attachedDatabase, alias);
  }
}

class QuranMemoCard extends DataClass implements Insertable<QuranMemoCard> {
  final int surah;
  final int fromAyah;
  final int toAyah;

  /// Number of successful reviews in a row.
  final int step;
  final String dueDay;
  const QuranMemoCard({
    required this.surah,
    required this.fromAyah,
    required this.toAyah,
    required this.step,
    required this.dueDay,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['surah'] = Variable<int>(surah);
    map['from_ayah'] = Variable<int>(fromAyah);
    map['to_ayah'] = Variable<int>(toAyah);
    map['step'] = Variable<int>(step);
    map['due_day'] = Variable<String>(dueDay);
    return map;
  }

  QuranMemoCardsCompanion toCompanion(bool nullToAbsent) {
    return QuranMemoCardsCompanion(
      surah: Value(surah),
      fromAyah: Value(fromAyah),
      toAyah: Value(toAyah),
      step: Value(step),
      dueDay: Value(dueDay),
    );
  }

  factory QuranMemoCard.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return QuranMemoCard(
      surah: serializer.fromJson<int>(json['surah']),
      fromAyah: serializer.fromJson<int>(json['fromAyah']),
      toAyah: serializer.fromJson<int>(json['toAyah']),
      step: serializer.fromJson<int>(json['step']),
      dueDay: serializer.fromJson<String>(json['dueDay']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'surah': serializer.toJson<int>(surah),
      'fromAyah': serializer.toJson<int>(fromAyah),
      'toAyah': serializer.toJson<int>(toAyah),
      'step': serializer.toJson<int>(step),
      'dueDay': serializer.toJson<String>(dueDay),
    };
  }

  QuranMemoCard copyWith({
    int? surah,
    int? fromAyah,
    int? toAyah,
    int? step,
    String? dueDay,
  }) => QuranMemoCard(
    surah: surah ?? this.surah,
    fromAyah: fromAyah ?? this.fromAyah,
    toAyah: toAyah ?? this.toAyah,
    step: step ?? this.step,
    dueDay: dueDay ?? this.dueDay,
  );
  QuranMemoCard copyWithCompanion(QuranMemoCardsCompanion data) {
    return QuranMemoCard(
      surah: data.surah.present ? data.surah.value : this.surah,
      fromAyah: data.fromAyah.present ? data.fromAyah.value : this.fromAyah,
      toAyah: data.toAyah.present ? data.toAyah.value : this.toAyah,
      step: data.step.present ? data.step.value : this.step,
      dueDay: data.dueDay.present ? data.dueDay.value : this.dueDay,
    );
  }

  @override
  String toString() {
    return (StringBuffer('QuranMemoCard(')
          ..write('surah: $surah, ')
          ..write('fromAyah: $fromAyah, ')
          ..write('toAyah: $toAyah, ')
          ..write('step: $step, ')
          ..write('dueDay: $dueDay')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(surah, fromAyah, toAyah, step, dueDay);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is QuranMemoCard &&
          other.surah == this.surah &&
          other.fromAyah == this.fromAyah &&
          other.toAyah == this.toAyah &&
          other.step == this.step &&
          other.dueDay == this.dueDay);
}

class QuranMemoCardsCompanion extends UpdateCompanion<QuranMemoCard> {
  final Value<int> surah;
  final Value<int> fromAyah;
  final Value<int> toAyah;
  final Value<int> step;
  final Value<String> dueDay;
  final Value<int> rowid;
  const QuranMemoCardsCompanion({
    this.surah = const Value.absent(),
    this.fromAyah = const Value.absent(),
    this.toAyah = const Value.absent(),
    this.step = const Value.absent(),
    this.dueDay = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  QuranMemoCardsCompanion.insert({
    required int surah,
    required int fromAyah,
    required int toAyah,
    this.step = const Value.absent(),
    required String dueDay,
    this.rowid = const Value.absent(),
  }) : surah = Value(surah),
       fromAyah = Value(fromAyah),
       toAyah = Value(toAyah),
       dueDay = Value(dueDay);
  static Insertable<QuranMemoCard> custom({
    Expression<int>? surah,
    Expression<int>? fromAyah,
    Expression<int>? toAyah,
    Expression<int>? step,
    Expression<String>? dueDay,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (surah != null) 'surah': surah,
      if (fromAyah != null) 'from_ayah': fromAyah,
      if (toAyah != null) 'to_ayah': toAyah,
      if (step != null) 'step': step,
      if (dueDay != null) 'due_day': dueDay,
      if (rowid != null) 'rowid': rowid,
    });
  }

  QuranMemoCardsCompanion copyWith({
    Value<int>? surah,
    Value<int>? fromAyah,
    Value<int>? toAyah,
    Value<int>? step,
    Value<String>? dueDay,
    Value<int>? rowid,
  }) {
    return QuranMemoCardsCompanion(
      surah: surah ?? this.surah,
      fromAyah: fromAyah ?? this.fromAyah,
      toAyah: toAyah ?? this.toAyah,
      step: step ?? this.step,
      dueDay: dueDay ?? this.dueDay,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (surah.present) {
      map['surah'] = Variable<int>(surah.value);
    }
    if (fromAyah.present) {
      map['from_ayah'] = Variable<int>(fromAyah.value);
    }
    if (toAyah.present) {
      map['to_ayah'] = Variable<int>(toAyah.value);
    }
    if (step.present) {
      map['step'] = Variable<int>(step.value);
    }
    if (dueDay.present) {
      map['due_day'] = Variable<String>(dueDay.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('QuranMemoCardsCompanion(')
          ..write('surah: $surah, ')
          ..write('fromAyah: $fromAyah, ')
          ..write('toAyah: $toAyah, ')
          ..write('step: $step, ')
          ..write('dueDay: $dueDay, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $SessionsTable sessions = $SessionsTable(this);
  late final $CountsTable counts = $CountsTable(this);
  late final $FavoritesTable favorites = $FavoritesTable(this);
  late final $MemoCardsTable memoCards = $MemoCardsTable(this);
  late final $TasbihEntriesTable tasbihEntries = $TasbihEntriesTable(this);
  late final $KeyValuesTable keyValues = $KeyValuesTable(this);
  late final $MyWirdItemsTable myWirdItems = $MyWirdItemsTable(this);
  late final $MyWirdDaysTable myWirdDays = $MyWirdDaysTable(this);
  late final $MyWirdCountsTable myWirdCounts = $MyWirdCountsTable(this);
  late final $QuranBookmarksTable quranBookmarks = $QuranBookmarksTable(this);
  late final $QuranReadingDaysTable quranReadingDays = $QuranReadingDaysTable(
    this,
  );
  late final $KhatmasTable khatmas = $KhatmasTable(this);
  late final $QuranMemoCardsTable quranMemoCards = $QuranMemoCardsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    sessions,
    counts,
    favorites,
    memoCards,
    tasbihEntries,
    keyValues,
    myWirdItems,
    myWirdDays,
    myWirdCounts,
    quranBookmarks,
    quranReadingDays,
    khatmas,
    quranMemoCards,
  ];
}

typedef $$SessionsTableCreateCompanionBuilder = SessionsCompanion Function({
  required String day,
  required String kind,
  Value<String?> currentId,
  Value<int?> minutes,
  Value<String?> selectedIds,
  Value<DateTime?> completedAt,
  Value<int> rowid,
});
typedef $$SessionsTableUpdateCompanionBuilder = SessionsCompanion Function({
  Value<String> day,
  Value<String> kind,
  Value<String?> currentId,
  Value<int?> minutes,
  Value<String?> selectedIds,
  Value<DateTime?> completedAt,
  Value<int> rowid,
});

class $$SessionsTableFilterComposer
    extends Composer<_$AppDatabase, $SessionsTable> {
  $$SessionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get currentId => $composableBuilder(
    column: $table.currentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get minutes => $composableBuilder(
    column: $table.minutes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get selectedIds => $composableBuilder(
    column: $table.selectedIds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SessionsTableOrderingComposer
    extends Composer<_$AppDatabase, $SessionsTable> {
  $$SessionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get currentId => $composableBuilder(
    column: $table.currentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get minutes => $composableBuilder(
    column: $table.minutes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get selectedIds => $composableBuilder(
    column: $table.selectedIds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SessionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SessionsTable> {
  $$SessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get currentId =>
      $composableBuilder(column: $table.currentId, builder: (column) => column);

  GeneratedColumn<int> get minutes =>
      $composableBuilder(column: $table.minutes, builder: (column) => column);

  GeneratedColumn<String> get selectedIds => $composableBuilder(
    column: $table.selectedIds,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => column,
  );
}

class $$SessionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SessionsTable,
          Session,
          $$SessionsTableFilterComposer,
          $$SessionsTableOrderingComposer,
          $$SessionsTableAnnotationComposer,
          $$SessionsTableCreateCompanionBuilder,
          $$SessionsTableUpdateCompanionBuilder,
          (Session, BaseReferences<_$AppDatabase, $SessionsTable, Session>),
          Session,
          PrefetchHooks Function()
        > {
  $$SessionsTableTableManager(_$AppDatabase db, $SessionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SessionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> day = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String?> currentId = const Value.absent(),
                Value<int?> minutes = const Value.absent(),
                Value<String?> selectedIds = const Value.absent(),
                Value<DateTime?> completedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SessionsCompanion(
                day: day,
                kind: kind,
                currentId: currentId,
                minutes: minutes,
                selectedIds: selectedIds,
                completedAt: completedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String day,
                required String kind,
                Value<String?> currentId = const Value.absent(),
                Value<int?> minutes = const Value.absent(),
                Value<String?> selectedIds = const Value.absent(),
                Value<DateTime?> completedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SessionsCompanion.insert(
                day: day,
                kind: kind,
                currentId: currentId,
                minutes: minutes,
                selectedIds: selectedIds,
                completedAt: completedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SessionsTable, Session>(table),
                  BaseReferences<_$AppDatabase, $SessionsTable, Session>(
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

typedef $$SessionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SessionsTable,
      Session,
      $$SessionsTableFilterComposer,
      $$SessionsTableOrderingComposer,
      $$SessionsTableAnnotationComposer,
      $$SessionsTableCreateCompanionBuilder,
      $$SessionsTableUpdateCompanionBuilder,
      (Session, BaseReferences<_$AppDatabase, $SessionsTable, Session>),
      Session,
      PrefetchHooks Function()
    >;
typedef $$CountsTableCreateCompanionBuilder = CountsCompanion Function({
  required String day,
  required String kind,
  required String dhikrId,
  required int count,
  Value<bool> skipped,
  Value<int> rowid,
});
typedef $$CountsTableUpdateCompanionBuilder = CountsCompanion Function({
  Value<String> day,
  Value<String> kind,
  Value<String> dhikrId,
  Value<int> count,
  Value<bool> skipped,
  Value<int> rowid,
});

class $$CountsTableFilterComposer
    extends Composer<_$AppDatabase, $CountsTable> {
  $$CountsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dhikrId => $composableBuilder(
    column: $table.dhikrId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get count => $composableBuilder(
    column: $table.count,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get skipped => $composableBuilder(
    column: $table.skipped,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CountsTableOrderingComposer
    extends Composer<_$AppDatabase, $CountsTable> {
  $$CountsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dhikrId => $composableBuilder(
    column: $table.dhikrId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get count => $composableBuilder(
    column: $table.count,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get skipped => $composableBuilder(
    column: $table.skipped,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CountsTableAnnotationComposer
    extends Composer<_$AppDatabase, $CountsTable> {
  $$CountsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get dhikrId =>
      $composableBuilder(column: $table.dhikrId, builder: (column) => column);

  GeneratedColumn<int> get count =>
      $composableBuilder(column: $table.count, builder: (column) => column);

  GeneratedColumn<bool> get skipped =>
      $composableBuilder(column: $table.skipped, builder: (column) => column);
}

class $$CountsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CountsTable,
          Count,
          $$CountsTableFilterComposer,
          $$CountsTableOrderingComposer,
          $$CountsTableAnnotationComposer,
          $$CountsTableCreateCompanionBuilder,
          $$CountsTableUpdateCompanionBuilder,
          (Count, BaseReferences<_$AppDatabase, $CountsTable, Count>),
          Count,
          PrefetchHooks Function()
        > {
  $$CountsTableTableManager(_$AppDatabase db, $CountsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CountsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CountsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CountsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> day = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> dhikrId = const Value.absent(),
                Value<int> count = const Value.absent(),
                Value<bool> skipped = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CountsCompanion(
                day: day,
                kind: kind,
                dhikrId: dhikrId,
                count: count,
                skipped: skipped,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String day,
                required String kind,
                required String dhikrId,
                required int count,
                Value<bool> skipped = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CountsCompanion.insert(
                day: day,
                kind: kind,
                dhikrId: dhikrId,
                count: count,
                skipped: skipped,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CountsTable, Count>(table),
                  BaseReferences<_$AppDatabase, $CountsTable, Count>(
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

typedef $$CountsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CountsTable,
      Count,
      $$CountsTableFilterComposer,
      $$CountsTableOrderingComposer,
      $$CountsTableAnnotationComposer,
      $$CountsTableCreateCompanionBuilder,
      $$CountsTableUpdateCompanionBuilder,
      (Count, BaseReferences<_$AppDatabase, $CountsTable, Count>),
      Count,
      PrefetchHooks Function()
    >;
typedef $$FavoritesTableCreateCompanionBuilder = FavoritesCompanion Function({
  required String dhikrId,
  required DateTime addedAt,
  Value<int> rowid,
});
typedef $$FavoritesTableUpdateCompanionBuilder = FavoritesCompanion Function({
  Value<String> dhikrId,
  Value<DateTime> addedAt,
  Value<int> rowid,
});

class $$FavoritesTableFilterComposer
    extends Composer<_$AppDatabase, $FavoritesTable> {
  $$FavoritesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get dhikrId => $composableBuilder(
    column: $table.dhikrId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FavoritesTableOrderingComposer
    extends Composer<_$AppDatabase, $FavoritesTable> {
  $$FavoritesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get dhikrId => $composableBuilder(
    column: $table.dhikrId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FavoritesTableAnnotationComposer
    extends Composer<_$AppDatabase, $FavoritesTable> {
  $$FavoritesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get dhikrId =>
      $composableBuilder(column: $table.dhikrId, builder: (column) => column);

  GeneratedColumn<DateTime> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);
}

class $$FavoritesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FavoritesTable,
          Favorite,
          $$FavoritesTableFilterComposer,
          $$FavoritesTableOrderingComposer,
          $$FavoritesTableAnnotationComposer,
          $$FavoritesTableCreateCompanionBuilder,
          $$FavoritesTableUpdateCompanionBuilder,
          (Favorite, BaseReferences<_$AppDatabase, $FavoritesTable, Favorite>),
          Favorite,
          PrefetchHooks Function()
        > {
  $$FavoritesTableTableManager(_$AppDatabase db, $FavoritesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FavoritesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FavoritesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FavoritesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> dhikrId = const Value.absent(),
                Value<DateTime> addedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FavoritesCompanion(
                dhikrId: dhikrId,
                addedAt: addedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String dhikrId,
                required DateTime addedAt,
                Value<int> rowid = const Value.absent(),
              }) => FavoritesCompanion.insert(
                dhikrId: dhikrId,
                addedAt: addedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FavoritesTable, Favorite>(table),
                  BaseReferences<_$AppDatabase, $FavoritesTable, Favorite>(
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

typedef $$FavoritesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FavoritesTable,
      Favorite,
      $$FavoritesTableFilterComposer,
      $$FavoritesTableOrderingComposer,
      $$FavoritesTableAnnotationComposer,
      $$FavoritesTableCreateCompanionBuilder,
      $$FavoritesTableUpdateCompanionBuilder,
      (Favorite, BaseReferences<_$AppDatabase, $FavoritesTable, Favorite>),
      Favorite,
      PrefetchHooks Function()
    >;
typedef $$MemoCardsTableCreateCompanionBuilder = MemoCardsCompanion Function({
  required String dhikrId,
  Value<int> step,
  required String dueDay,
  Value<int> rowid,
});
typedef $$MemoCardsTableUpdateCompanionBuilder = MemoCardsCompanion Function({
  Value<String> dhikrId,
  Value<int> step,
  Value<String> dueDay,
  Value<int> rowid,
});

class $$MemoCardsTableFilterComposer
    extends Composer<_$AppDatabase, $MemoCardsTable> {
  $$MemoCardsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get dhikrId => $composableBuilder(
    column: $table.dhikrId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get step => $composableBuilder(
    column: $table.step,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dueDay => $composableBuilder(
    column: $table.dueDay,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MemoCardsTableOrderingComposer
    extends Composer<_$AppDatabase, $MemoCardsTable> {
  $$MemoCardsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get dhikrId => $composableBuilder(
    column: $table.dhikrId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get step => $composableBuilder(
    column: $table.step,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dueDay => $composableBuilder(
    column: $table.dueDay,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MemoCardsTableAnnotationComposer
    extends Composer<_$AppDatabase, $MemoCardsTable> {
  $$MemoCardsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get dhikrId =>
      $composableBuilder(column: $table.dhikrId, builder: (column) => column);

  GeneratedColumn<int> get step =>
      $composableBuilder(column: $table.step, builder: (column) => column);

  GeneratedColumn<String> get dueDay =>
      $composableBuilder(column: $table.dueDay, builder: (column) => column);
}

class $$MemoCardsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $MemoCardsTable,
          MemoCard,
          $$MemoCardsTableFilterComposer,
          $$MemoCardsTableOrderingComposer,
          $$MemoCardsTableAnnotationComposer,
          $$MemoCardsTableCreateCompanionBuilder,
          $$MemoCardsTableUpdateCompanionBuilder,
          (MemoCard, BaseReferences<_$AppDatabase, $MemoCardsTable, MemoCard>),
          MemoCard,
          PrefetchHooks Function()
        > {
  $$MemoCardsTableTableManager(_$AppDatabase db, $MemoCardsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MemoCardsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MemoCardsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MemoCardsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> dhikrId = const Value.absent(),
                Value<int> step = const Value.absent(),
                Value<String> dueDay = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MemoCardsCompanion(
                dhikrId: dhikrId,
                step: step,
                dueDay: dueDay,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String dhikrId,
                Value<int> step = const Value.absent(),
                required String dueDay,
                Value<int> rowid = const Value.absent(),
              }) => MemoCardsCompanion.insert(
                dhikrId: dhikrId,
                step: step,
                dueDay: dueDay,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MemoCardsTable, MemoCard>(table),
                  BaseReferences<_$AppDatabase, $MemoCardsTable, MemoCard>(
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

typedef $$MemoCardsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $MemoCardsTable,
      MemoCard,
      $$MemoCardsTableFilterComposer,
      $$MemoCardsTableOrderingComposer,
      $$MemoCardsTableAnnotationComposer,
      $$MemoCardsTableCreateCompanionBuilder,
      $$MemoCardsTableUpdateCompanionBuilder,
      (MemoCard, BaseReferences<_$AppDatabase, $MemoCardsTable, MemoCard>),
      MemoCard,
      PrefetchHooks Function()
    >;
typedef $$TasbihEntriesTableCreateCompanionBuilder =
    TasbihEntriesCompanion Function({
      Value<int> id,
      required DateTime finishedAt,
      required int count,
      Value<int?> target,
    });
typedef $$TasbihEntriesTableUpdateCompanionBuilder =
    TasbihEntriesCompanion Function({
      Value<int> id,
      Value<DateTime> finishedAt,
      Value<int> count,
      Value<int?> target,
    });

class $$TasbihEntriesTableFilterComposer
    extends Composer<_$AppDatabase, $TasbihEntriesTable> {
  $$TasbihEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get finishedAt => $composableBuilder(
    column: $table.finishedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get count => $composableBuilder(
    column: $table.count,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get target => $composableBuilder(
    column: $table.target,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TasbihEntriesTableOrderingComposer
    extends Composer<_$AppDatabase, $TasbihEntriesTable> {
  $$TasbihEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get finishedAt => $composableBuilder(
    column: $table.finishedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get count => $composableBuilder(
    column: $table.count,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get target => $composableBuilder(
    column: $table.target,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TasbihEntriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $TasbihEntriesTable> {
  $$TasbihEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get finishedAt => $composableBuilder(
    column: $table.finishedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get count =>
      $composableBuilder(column: $table.count, builder: (column) => column);

  GeneratedColumn<int> get target =>
      $composableBuilder(column: $table.target, builder: (column) => column);
}

class $$TasbihEntriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TasbihEntriesTable,
          TasbihEntry,
          $$TasbihEntriesTableFilterComposer,
          $$TasbihEntriesTableOrderingComposer,
          $$TasbihEntriesTableAnnotationComposer,
          $$TasbihEntriesTableCreateCompanionBuilder,
          $$TasbihEntriesTableUpdateCompanionBuilder,
          (
            TasbihEntry,
            BaseReferences<_$AppDatabase, $TasbihEntriesTable, TasbihEntry>,
          ),
          TasbihEntry,
          PrefetchHooks Function()
        > {
  $$TasbihEntriesTableTableManager(_$AppDatabase db, $TasbihEntriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TasbihEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TasbihEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TasbihEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<DateTime> finishedAt = const Value.absent(),
                Value<int> count = const Value.absent(),
                Value<int?> target = const Value.absent(),
              }) => TasbihEntriesCompanion(
                id: id,
                finishedAt: finishedAt,
                count: count,
                target: target,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required DateTime finishedAt,
                required int count,
                Value<int?> target = const Value.absent(),
              }) => TasbihEntriesCompanion.insert(
                id: id,
                finishedAt: finishedAt,
                count: count,
                target: target,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TasbihEntriesTable, TasbihEntry>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $TasbihEntriesTable,
                    TasbihEntry
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TasbihEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TasbihEntriesTable,
      TasbihEntry,
      $$TasbihEntriesTableFilterComposer,
      $$TasbihEntriesTableOrderingComposer,
      $$TasbihEntriesTableAnnotationComposer,
      $$TasbihEntriesTableCreateCompanionBuilder,
      $$TasbihEntriesTableUpdateCompanionBuilder,
      (
        TasbihEntry,
        BaseReferences<_$AppDatabase, $TasbihEntriesTable, TasbihEntry>,
      ),
      TasbihEntry,
      PrefetchHooks Function()
    >;
typedef $$KeyValuesTableCreateCompanionBuilder = KeyValuesCompanion Function({
  required String key,
  required String value,
  Value<int> rowid,
});
typedef $$KeyValuesTableUpdateCompanionBuilder = KeyValuesCompanion Function({
  Value<String> key,
  Value<String> value,
  Value<int> rowid,
});

class $$KeyValuesTableFilterComposer
    extends Composer<_$AppDatabase, $KeyValuesTable> {
  $$KeyValuesTableFilterComposer({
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
}

class $$KeyValuesTableOrderingComposer
    extends Composer<_$AppDatabase, $KeyValuesTable> {
  $$KeyValuesTableOrderingComposer({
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
}

class $$KeyValuesTableAnnotationComposer
    extends Composer<_$AppDatabase, $KeyValuesTable> {
  $$KeyValuesTableAnnotationComposer({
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
}

class $$KeyValuesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $KeyValuesTable,
          KeyValue,
          $$KeyValuesTableFilterComposer,
          $$KeyValuesTableOrderingComposer,
          $$KeyValuesTableAnnotationComposer,
          $$KeyValuesTableCreateCompanionBuilder,
          $$KeyValuesTableUpdateCompanionBuilder,
          (KeyValue, BaseReferences<_$AppDatabase, $KeyValuesTable, KeyValue>),
          KeyValue,
          PrefetchHooks Function()
        > {
  $$KeyValuesTableTableManager(_$AppDatabase db, $KeyValuesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$KeyValuesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$KeyValuesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$KeyValuesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => KeyValuesCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback: ({
            required String key,
            required String value,
            Value<int> rowid = const Value.absent(),
          }) => KeyValuesCompanion.insert(key: key, value: value, rowid: rowid),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$KeyValuesTable, KeyValue>(table),
                  BaseReferences<_$AppDatabase, $KeyValuesTable, KeyValue>(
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

typedef $$KeyValuesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $KeyValuesTable,
      KeyValue,
      $$KeyValuesTableFilterComposer,
      $$KeyValuesTableOrderingComposer,
      $$KeyValuesTableAnnotationComposer,
      $$KeyValuesTableCreateCompanionBuilder,
      $$KeyValuesTableUpdateCompanionBuilder,
      (KeyValue, BaseReferences<_$AppDatabase, $KeyValuesTable, KeyValue>),
      KeyValue,
      PrefetchHooks Function()
    >;
typedef $$MyWirdItemsTableCreateCompanionBuilder =
    MyWirdItemsCompanion Function({
      required int wird,
      required String dhikrId,
      required int position,
      required int times,
      Value<int> rowid,
    });
typedef $$MyWirdItemsTableUpdateCompanionBuilder =
    MyWirdItemsCompanion Function({
      Value<int> wird,
      Value<String> dhikrId,
      Value<int> position,
      Value<int> times,
      Value<int> rowid,
    });

class $$MyWirdItemsTableFilterComposer
    extends Composer<_$AppDatabase, $MyWirdItemsTable> {
  $$MyWirdItemsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get wird => $composableBuilder(
    column: $table.wird,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dhikrId => $composableBuilder(
    column: $table.dhikrId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get times => $composableBuilder(
    column: $table.times,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MyWirdItemsTableOrderingComposer
    extends Composer<_$AppDatabase, $MyWirdItemsTable> {
  $$MyWirdItemsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get wird => $composableBuilder(
    column: $table.wird,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dhikrId => $composableBuilder(
    column: $table.dhikrId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get times => $composableBuilder(
    column: $table.times,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MyWirdItemsTableAnnotationComposer
    extends Composer<_$AppDatabase, $MyWirdItemsTable> {
  $$MyWirdItemsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get wird =>
      $composableBuilder(column: $table.wird, builder: (column) => column);

  GeneratedColumn<String> get dhikrId =>
      $composableBuilder(column: $table.dhikrId, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<int> get times =>
      $composableBuilder(column: $table.times, builder: (column) => column);
}

class $$MyWirdItemsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $MyWirdItemsTable,
          MyWirdItem,
          $$MyWirdItemsTableFilterComposer,
          $$MyWirdItemsTableOrderingComposer,
          $$MyWirdItemsTableAnnotationComposer,
          $$MyWirdItemsTableCreateCompanionBuilder,
          $$MyWirdItemsTableUpdateCompanionBuilder,
          (
            MyWirdItem,
            BaseReferences<_$AppDatabase, $MyWirdItemsTable, MyWirdItem>,
          ),
          MyWirdItem,
          PrefetchHooks Function()
        > {
  $$MyWirdItemsTableTableManager(_$AppDatabase db, $MyWirdItemsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MyWirdItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MyWirdItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MyWirdItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> wird = const Value.absent(),
                Value<String> dhikrId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<int> times = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MyWirdItemsCompanion(
                wird: wird,
                dhikrId: dhikrId,
                position: position,
                times: times,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int wird,
                required String dhikrId,
                required int position,
                required int times,
                Value<int> rowid = const Value.absent(),
              }) => MyWirdItemsCompanion.insert(
                wird: wird,
                dhikrId: dhikrId,
                position: position,
                times: times,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MyWirdItemsTable, MyWirdItem>(table),
                  BaseReferences<_$AppDatabase, $MyWirdItemsTable, MyWirdItem>(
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

typedef $$MyWirdItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $MyWirdItemsTable,
      MyWirdItem,
      $$MyWirdItemsTableFilterComposer,
      $$MyWirdItemsTableOrderingComposer,
      $$MyWirdItemsTableAnnotationComposer,
      $$MyWirdItemsTableCreateCompanionBuilder,
      $$MyWirdItemsTableUpdateCompanionBuilder,
      (
        MyWirdItem,
        BaseReferences<_$AppDatabase, $MyWirdItemsTable, MyWirdItem>,
      ),
      MyWirdItem,
      PrefetchHooks Function()
    >;
typedef $$MyWirdDaysTableCreateCompanionBuilder = MyWirdDaysCompanion Function({
  required int wird,
  required String day,
  Value<String?> currentId,
  Value<DateTime?> completedAt,
  Value<int> rowid,
});
typedef $$MyWirdDaysTableUpdateCompanionBuilder = MyWirdDaysCompanion Function({
  Value<int> wird,
  Value<String> day,
  Value<String?> currentId,
  Value<DateTime?> completedAt,
  Value<int> rowid,
});

class $$MyWirdDaysTableFilterComposer
    extends Composer<_$AppDatabase, $MyWirdDaysTable> {
  $$MyWirdDaysTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get wird => $composableBuilder(
    column: $table.wird,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get currentId => $composableBuilder(
    column: $table.currentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MyWirdDaysTableOrderingComposer
    extends Composer<_$AppDatabase, $MyWirdDaysTable> {
  $$MyWirdDaysTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get wird => $composableBuilder(
    column: $table.wird,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get currentId => $composableBuilder(
    column: $table.currentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MyWirdDaysTableAnnotationComposer
    extends Composer<_$AppDatabase, $MyWirdDaysTable> {
  $$MyWirdDaysTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get wird =>
      $composableBuilder(column: $table.wird, builder: (column) => column);

  GeneratedColumn<String> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<String> get currentId =>
      $composableBuilder(column: $table.currentId, builder: (column) => column);

  GeneratedColumn<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => column,
  );
}

class $$MyWirdDaysTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $MyWirdDaysTable,
          MyWirdDay,
          $$MyWirdDaysTableFilterComposer,
          $$MyWirdDaysTableOrderingComposer,
          $$MyWirdDaysTableAnnotationComposer,
          $$MyWirdDaysTableCreateCompanionBuilder,
          $$MyWirdDaysTableUpdateCompanionBuilder,
          (
            MyWirdDay,
            BaseReferences<_$AppDatabase, $MyWirdDaysTable, MyWirdDay>,
          ),
          MyWirdDay,
          PrefetchHooks Function()
        > {
  $$MyWirdDaysTableTableManager(_$AppDatabase db, $MyWirdDaysTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MyWirdDaysTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MyWirdDaysTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MyWirdDaysTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> wird = const Value.absent(),
                Value<String> day = const Value.absent(),
                Value<String?> currentId = const Value.absent(),
                Value<DateTime?> completedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MyWirdDaysCompanion(
                wird: wird,
                day: day,
                currentId: currentId,
                completedAt: completedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int wird,
                required String day,
                Value<String?> currentId = const Value.absent(),
                Value<DateTime?> completedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MyWirdDaysCompanion.insert(
                wird: wird,
                day: day,
                currentId: currentId,
                completedAt: completedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MyWirdDaysTable, MyWirdDay>(table),
                  BaseReferences<_$AppDatabase, $MyWirdDaysTable, MyWirdDay>(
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

typedef $$MyWirdDaysTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $MyWirdDaysTable,
      MyWirdDay,
      $$MyWirdDaysTableFilterComposer,
      $$MyWirdDaysTableOrderingComposer,
      $$MyWirdDaysTableAnnotationComposer,
      $$MyWirdDaysTableCreateCompanionBuilder,
      $$MyWirdDaysTableUpdateCompanionBuilder,
      (MyWirdDay, BaseReferences<_$AppDatabase, $MyWirdDaysTable, MyWirdDay>),
      MyWirdDay,
      PrefetchHooks Function()
    >;
typedef $$MyWirdCountsTableCreateCompanionBuilder =
    MyWirdCountsCompanion Function({
      required int wird,
      required String day,
      required String dhikrId,
      required int count,
      Value<bool> skipped,
      Value<int> rowid,
    });
typedef $$MyWirdCountsTableUpdateCompanionBuilder =
    MyWirdCountsCompanion Function({
      Value<int> wird,
      Value<String> day,
      Value<String> dhikrId,
      Value<int> count,
      Value<bool> skipped,
      Value<int> rowid,
    });

class $$MyWirdCountsTableFilterComposer
    extends Composer<_$AppDatabase, $MyWirdCountsTable> {
  $$MyWirdCountsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get wird => $composableBuilder(
    column: $table.wird,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dhikrId => $composableBuilder(
    column: $table.dhikrId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get count => $composableBuilder(
    column: $table.count,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get skipped => $composableBuilder(
    column: $table.skipped,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MyWirdCountsTableOrderingComposer
    extends Composer<_$AppDatabase, $MyWirdCountsTable> {
  $$MyWirdCountsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get wird => $composableBuilder(
    column: $table.wird,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dhikrId => $composableBuilder(
    column: $table.dhikrId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get count => $composableBuilder(
    column: $table.count,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get skipped => $composableBuilder(
    column: $table.skipped,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MyWirdCountsTableAnnotationComposer
    extends Composer<_$AppDatabase, $MyWirdCountsTable> {
  $$MyWirdCountsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get wird =>
      $composableBuilder(column: $table.wird, builder: (column) => column);

  GeneratedColumn<String> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<String> get dhikrId =>
      $composableBuilder(column: $table.dhikrId, builder: (column) => column);

  GeneratedColumn<int> get count =>
      $composableBuilder(column: $table.count, builder: (column) => column);

  GeneratedColumn<bool> get skipped =>
      $composableBuilder(column: $table.skipped, builder: (column) => column);
}

class $$MyWirdCountsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $MyWirdCountsTable,
          MyWirdCount,
          $$MyWirdCountsTableFilterComposer,
          $$MyWirdCountsTableOrderingComposer,
          $$MyWirdCountsTableAnnotationComposer,
          $$MyWirdCountsTableCreateCompanionBuilder,
          $$MyWirdCountsTableUpdateCompanionBuilder,
          (
            MyWirdCount,
            BaseReferences<_$AppDatabase, $MyWirdCountsTable, MyWirdCount>,
          ),
          MyWirdCount,
          PrefetchHooks Function()
        > {
  $$MyWirdCountsTableTableManager(_$AppDatabase db, $MyWirdCountsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MyWirdCountsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MyWirdCountsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MyWirdCountsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> wird = const Value.absent(),
                Value<String> day = const Value.absent(),
                Value<String> dhikrId = const Value.absent(),
                Value<int> count = const Value.absent(),
                Value<bool> skipped = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MyWirdCountsCompanion(
                wird: wird,
                day: day,
                dhikrId: dhikrId,
                count: count,
                skipped: skipped,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int wird,
                required String day,
                required String dhikrId,
                required int count,
                Value<bool> skipped = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MyWirdCountsCompanion.insert(
                wird: wird,
                day: day,
                dhikrId: dhikrId,
                count: count,
                skipped: skipped,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MyWirdCountsTable, MyWirdCount>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $MyWirdCountsTable,
                    MyWirdCount
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MyWirdCountsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $MyWirdCountsTable,
      MyWirdCount,
      $$MyWirdCountsTableFilterComposer,
      $$MyWirdCountsTableOrderingComposer,
      $$MyWirdCountsTableAnnotationComposer,
      $$MyWirdCountsTableCreateCompanionBuilder,
      $$MyWirdCountsTableUpdateCompanionBuilder,
      (
        MyWirdCount,
        BaseReferences<_$AppDatabase, $MyWirdCountsTable, MyWirdCount>,
      ),
      MyWirdCount,
      PrefetchHooks Function()
    >;
typedef $$QuranBookmarksTableCreateCompanionBuilder =
    QuranBookmarksCompanion Function({
      required int surah,
      required int ayah,
      required int color,
      required DateTime createdAt,
      Value<String?> note,
      Value<int> rowid,
    });
typedef $$QuranBookmarksTableUpdateCompanionBuilder =
    QuranBookmarksCompanion Function({
      Value<int> surah,
      Value<int> ayah,
      Value<int> color,
      Value<DateTime> createdAt,
      Value<String?> note,
      Value<int> rowid,
    });

class $$QuranBookmarksTableFilterComposer
    extends Composer<_$AppDatabase, $QuranBookmarksTable> {
  $$QuranBookmarksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get surah => $composableBuilder(
    column: $table.surah,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get ayah => $composableBuilder(
    column: $table.ayah,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );
}

class $$QuranBookmarksTableOrderingComposer
    extends Composer<_$AppDatabase, $QuranBookmarksTable> {
  $$QuranBookmarksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get surah => $composableBuilder(
    column: $table.surah,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get ayah => $composableBuilder(
    column: $table.ayah,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$QuranBookmarksTableAnnotationComposer
    extends Composer<_$AppDatabase, $QuranBookmarksTable> {
  $$QuranBookmarksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get surah =>
      $composableBuilder(column: $table.surah, builder: (column) => column);

  GeneratedColumn<int> get ayah =>
      $composableBuilder(column: $table.ayah, builder: (column) => column);

  GeneratedColumn<int> get color =>
      $composableBuilder(column: $table.color, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);
}

class $$QuranBookmarksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $QuranBookmarksTable,
          QuranBookmark,
          $$QuranBookmarksTableFilterComposer,
          $$QuranBookmarksTableOrderingComposer,
          $$QuranBookmarksTableAnnotationComposer,
          $$QuranBookmarksTableCreateCompanionBuilder,
          $$QuranBookmarksTableUpdateCompanionBuilder,
          (
            QuranBookmark,
            BaseReferences<_$AppDatabase, $QuranBookmarksTable, QuranBookmark>,
          ),
          QuranBookmark,
          PrefetchHooks Function()
        > {
  $$QuranBookmarksTableTableManager(
    _$AppDatabase db,
    $QuranBookmarksTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$QuranBookmarksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$QuranBookmarksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$QuranBookmarksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> surah = const Value.absent(),
                Value<int> ayah = const Value.absent(),
                Value<int> color = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => QuranBookmarksCompanion(
                surah: surah,
                ayah: ayah,
                color: color,
                createdAt: createdAt,
                note: note,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int surah,
                required int ayah,
                required int color,
                required DateTime createdAt,
                Value<String?> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => QuranBookmarksCompanion.insert(
                surah: surah,
                ayah: ayah,
                color: color,
                createdAt: createdAt,
                note: note,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$QuranBookmarksTable, QuranBookmark>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $QuranBookmarksTable,
                    QuranBookmark
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$QuranBookmarksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $QuranBookmarksTable,
      QuranBookmark,
      $$QuranBookmarksTableFilterComposer,
      $$QuranBookmarksTableOrderingComposer,
      $$QuranBookmarksTableAnnotationComposer,
      $$QuranBookmarksTableCreateCompanionBuilder,
      $$QuranBookmarksTableUpdateCompanionBuilder,
      (
        QuranBookmark,
        BaseReferences<_$AppDatabase, $QuranBookmarksTable, QuranBookmark>,
      ),
      QuranBookmark,
      PrefetchHooks Function()
    >;
typedef $$QuranReadingDaysTableCreateCompanionBuilder =
    QuranReadingDaysCompanion Function({
      required String day,
      required int verses,
      required int fromIndex,
      required int toIndex,
      Value<int> rowid,
    });
typedef $$QuranReadingDaysTableUpdateCompanionBuilder =
    QuranReadingDaysCompanion Function({
      Value<String> day,
      Value<int> verses,
      Value<int> fromIndex,
      Value<int> toIndex,
      Value<int> rowid,
    });

class $$QuranReadingDaysTableFilterComposer
    extends Composer<_$AppDatabase, $QuranReadingDaysTable> {
  $$QuranReadingDaysTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get verses => $composableBuilder(
    column: $table.verses,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fromIndex => $composableBuilder(
    column: $table.fromIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get toIndex => $composableBuilder(
    column: $table.toIndex,
    builder: (column) => ColumnFilters(column),
  );
}

class $$QuranReadingDaysTableOrderingComposer
    extends Composer<_$AppDatabase, $QuranReadingDaysTable> {
  $$QuranReadingDaysTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get verses => $composableBuilder(
    column: $table.verses,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fromIndex => $composableBuilder(
    column: $table.fromIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get toIndex => $composableBuilder(
    column: $table.toIndex,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$QuranReadingDaysTableAnnotationComposer
    extends Composer<_$AppDatabase, $QuranReadingDaysTable> {
  $$QuranReadingDaysTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<int> get verses =>
      $composableBuilder(column: $table.verses, builder: (column) => column);

  GeneratedColumn<int> get fromIndex =>
      $composableBuilder(column: $table.fromIndex, builder: (column) => column);

  GeneratedColumn<int> get toIndex =>
      $composableBuilder(column: $table.toIndex, builder: (column) => column);
}

class $$QuranReadingDaysTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $QuranReadingDaysTable,
          QuranReadingDay,
          $$QuranReadingDaysTableFilterComposer,
          $$QuranReadingDaysTableOrderingComposer,
          $$QuranReadingDaysTableAnnotationComposer,
          $$QuranReadingDaysTableCreateCompanionBuilder,
          $$QuranReadingDaysTableUpdateCompanionBuilder,
          (
            QuranReadingDay,
            BaseReferences<
              _$AppDatabase,
              $QuranReadingDaysTable,
              QuranReadingDay
            >,
          ),
          QuranReadingDay,
          PrefetchHooks Function()
        > {
  $$QuranReadingDaysTableTableManager(
    _$AppDatabase db,
    $QuranReadingDaysTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$QuranReadingDaysTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$QuranReadingDaysTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$QuranReadingDaysTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> day = const Value.absent(),
                Value<int> verses = const Value.absent(),
                Value<int> fromIndex = const Value.absent(),
                Value<int> toIndex = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => QuranReadingDaysCompanion(
                day: day,
                verses: verses,
                fromIndex: fromIndex,
                toIndex: toIndex,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String day,
                required int verses,
                required int fromIndex,
                required int toIndex,
                Value<int> rowid = const Value.absent(),
              }) => QuranReadingDaysCompanion.insert(
                day: day,
                verses: verses,
                fromIndex: fromIndex,
                toIndex: toIndex,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$QuranReadingDaysTable, QuranReadingDay>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $QuranReadingDaysTable,
                    QuranReadingDay
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$QuranReadingDaysTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $QuranReadingDaysTable,
      QuranReadingDay,
      $$QuranReadingDaysTableFilterComposer,
      $$QuranReadingDaysTableOrderingComposer,
      $$QuranReadingDaysTableAnnotationComposer,
      $$QuranReadingDaysTableCreateCompanionBuilder,
      $$QuranReadingDaysTableUpdateCompanionBuilder,
      (
        QuranReadingDay,
        BaseReferences<_$AppDatabase, $QuranReadingDaysTable, QuranReadingDay>,
      ),
      QuranReadingDay,
      PrefetchHooks Function()
    >;
typedef $$KhatmasTableCreateCompanionBuilder = KhatmasCompanion Function({
  Value<int> id,
  required String name,
  required String startDay,
  Value<String?> endDay,
  Value<int?> minutesPerDay,
  required int fromIndex,
  required int toIndex,
  Value<int?> reachedIndex,
  Value<DateTime?> finishedAt,
  Value<bool> shared,
  Value<String?> shareId,
  Value<int?> part,
  Value<int?> parts,
  Value<String?> pausedDay,
  Value<String?> progressDay,
  Value<int?> dayStart,
});
typedef $$KhatmasTableUpdateCompanionBuilder = KhatmasCompanion Function({
  Value<int> id,
  Value<String> name,
  Value<String> startDay,
  Value<String?> endDay,
  Value<int?> minutesPerDay,
  Value<int> fromIndex,
  Value<int> toIndex,
  Value<int?> reachedIndex,
  Value<DateTime?> finishedAt,
  Value<bool> shared,
  Value<String?> shareId,
  Value<int?> part,
  Value<int?> parts,
  Value<String?> pausedDay,
  Value<String?> progressDay,
  Value<int?> dayStart,
});

class $$KhatmasTableFilterComposer
    extends Composer<_$AppDatabase, $KhatmasTable> {
  $$KhatmasTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get startDay => $composableBuilder(
    column: $table.startDay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get endDay => $composableBuilder(
    column: $table.endDay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get minutesPerDay => $composableBuilder(
    column: $table.minutesPerDay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fromIndex => $composableBuilder(
    column: $table.fromIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get toIndex => $composableBuilder(
    column: $table.toIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get reachedIndex => $composableBuilder(
    column: $table.reachedIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get finishedAt => $composableBuilder(
    column: $table.finishedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get shared => $composableBuilder(
    column: $table.shared,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get shareId => $composableBuilder(
    column: $table.shareId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get part => $composableBuilder(
    column: $table.part,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get parts => $composableBuilder(
    column: $table.parts,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pausedDay => $composableBuilder(
    column: $table.pausedDay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get progressDay => $composableBuilder(
    column: $table.progressDay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dayStart => $composableBuilder(
    column: $table.dayStart,
    builder: (column) => ColumnFilters(column),
  );
}

class $$KhatmasTableOrderingComposer
    extends Composer<_$AppDatabase, $KhatmasTable> {
  $$KhatmasTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get startDay => $composableBuilder(
    column: $table.startDay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get endDay => $composableBuilder(
    column: $table.endDay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get minutesPerDay => $composableBuilder(
    column: $table.minutesPerDay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fromIndex => $composableBuilder(
    column: $table.fromIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get toIndex => $composableBuilder(
    column: $table.toIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get reachedIndex => $composableBuilder(
    column: $table.reachedIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get finishedAt => $composableBuilder(
    column: $table.finishedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get shared => $composableBuilder(
    column: $table.shared,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get shareId => $composableBuilder(
    column: $table.shareId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get part => $composableBuilder(
    column: $table.part,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get parts => $composableBuilder(
    column: $table.parts,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pausedDay => $composableBuilder(
    column: $table.pausedDay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get progressDay => $composableBuilder(
    column: $table.progressDay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dayStart => $composableBuilder(
    column: $table.dayStart,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$KhatmasTableAnnotationComposer
    extends Composer<_$AppDatabase, $KhatmasTable> {
  $$KhatmasTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get startDay =>
      $composableBuilder(column: $table.startDay, builder: (column) => column);

  GeneratedColumn<String> get endDay =>
      $composableBuilder(column: $table.endDay, builder: (column) => column);

  GeneratedColumn<int> get minutesPerDay => $composableBuilder(
    column: $table.minutesPerDay,
    builder: (column) => column,
  );

  GeneratedColumn<int> get fromIndex =>
      $composableBuilder(column: $table.fromIndex, builder: (column) => column);

  GeneratedColumn<int> get toIndex =>
      $composableBuilder(column: $table.toIndex, builder: (column) => column);

  GeneratedColumn<int> get reachedIndex => $composableBuilder(
    column: $table.reachedIndex,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get finishedAt => $composableBuilder(
    column: $table.finishedAt,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get shared =>
      $composableBuilder(column: $table.shared, builder: (column) => column);

  GeneratedColumn<String> get shareId =>
      $composableBuilder(column: $table.shareId, builder: (column) => column);

  GeneratedColumn<int> get part =>
      $composableBuilder(column: $table.part, builder: (column) => column);

  GeneratedColumn<int> get parts =>
      $composableBuilder(column: $table.parts, builder: (column) => column);

  GeneratedColumn<String> get pausedDay =>
      $composableBuilder(column: $table.pausedDay, builder: (column) => column);

  GeneratedColumn<String> get progressDay => $composableBuilder(
    column: $table.progressDay,
    builder: (column) => column,
  );

  GeneratedColumn<int> get dayStart =>
      $composableBuilder(column: $table.dayStart, builder: (column) => column);
}

class $$KhatmasTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $KhatmasTable,
          Khatma,
          $$KhatmasTableFilterComposer,
          $$KhatmasTableOrderingComposer,
          $$KhatmasTableAnnotationComposer,
          $$KhatmasTableCreateCompanionBuilder,
          $$KhatmasTableUpdateCompanionBuilder,
          (Khatma, BaseReferences<_$AppDatabase, $KhatmasTable, Khatma>),
          Khatma,
          PrefetchHooks Function()
        > {
  $$KhatmasTableTableManager(_$AppDatabase db, $KhatmasTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$KhatmasTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$KhatmasTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$KhatmasTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> startDay = const Value.absent(),
                Value<String?> endDay = const Value.absent(),
                Value<int?> minutesPerDay = const Value.absent(),
                Value<int> fromIndex = const Value.absent(),
                Value<int> toIndex = const Value.absent(),
                Value<int?> reachedIndex = const Value.absent(),
                Value<DateTime?> finishedAt = const Value.absent(),
                Value<bool> shared = const Value.absent(),
                Value<String?> shareId = const Value.absent(),
                Value<int?> part = const Value.absent(),
                Value<int?> parts = const Value.absent(),
                Value<String?> pausedDay = const Value.absent(),
                Value<String?> progressDay = const Value.absent(),
                Value<int?> dayStart = const Value.absent(),
              }) => KhatmasCompanion(
                id: id,
                name: name,
                startDay: startDay,
                endDay: endDay,
                minutesPerDay: minutesPerDay,
                fromIndex: fromIndex,
                toIndex: toIndex,
                reachedIndex: reachedIndex,
                finishedAt: finishedAt,
                shared: shared,
                shareId: shareId,
                part: part,
                parts: parts,
                pausedDay: pausedDay,
                progressDay: progressDay,
                dayStart: dayStart,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                required String startDay,
                Value<String?> endDay = const Value.absent(),
                Value<int?> minutesPerDay = const Value.absent(),
                required int fromIndex,
                required int toIndex,
                Value<int?> reachedIndex = const Value.absent(),
                Value<DateTime?> finishedAt = const Value.absent(),
                Value<bool> shared = const Value.absent(),
                Value<String?> shareId = const Value.absent(),
                Value<int?> part = const Value.absent(),
                Value<int?> parts = const Value.absent(),
                Value<String?> pausedDay = const Value.absent(),
                Value<String?> progressDay = const Value.absent(),
                Value<int?> dayStart = const Value.absent(),
              }) => KhatmasCompanion.insert(
                id: id,
                name: name,
                startDay: startDay,
                endDay: endDay,
                minutesPerDay: minutesPerDay,
                fromIndex: fromIndex,
                toIndex: toIndex,
                reachedIndex: reachedIndex,
                finishedAt: finishedAt,
                shared: shared,
                shareId: shareId,
                part: part,
                parts: parts,
                pausedDay: pausedDay,
                progressDay: progressDay,
                dayStart: dayStart,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$KhatmasTable, Khatma>(table),
                  BaseReferences<_$AppDatabase, $KhatmasTable, Khatma>(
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

typedef $$KhatmasTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $KhatmasTable,
      Khatma,
      $$KhatmasTableFilterComposer,
      $$KhatmasTableOrderingComposer,
      $$KhatmasTableAnnotationComposer,
      $$KhatmasTableCreateCompanionBuilder,
      $$KhatmasTableUpdateCompanionBuilder,
      (Khatma, BaseReferences<_$AppDatabase, $KhatmasTable, Khatma>),
      Khatma,
      PrefetchHooks Function()
    >;
typedef $$QuranMemoCardsTableCreateCompanionBuilder =
    QuranMemoCardsCompanion Function({
      required int surah,
      required int fromAyah,
      required int toAyah,
      Value<int> step,
      required String dueDay,
      Value<int> rowid,
    });
typedef $$QuranMemoCardsTableUpdateCompanionBuilder =
    QuranMemoCardsCompanion Function({
      Value<int> surah,
      Value<int> fromAyah,
      Value<int> toAyah,
      Value<int> step,
      Value<String> dueDay,
      Value<int> rowid,
    });

class $$QuranMemoCardsTableFilterComposer
    extends Composer<_$AppDatabase, $QuranMemoCardsTable> {
  $$QuranMemoCardsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get surah => $composableBuilder(
    column: $table.surah,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fromAyah => $composableBuilder(
    column: $table.fromAyah,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get toAyah => $composableBuilder(
    column: $table.toAyah,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get step => $composableBuilder(
    column: $table.step,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dueDay => $composableBuilder(
    column: $table.dueDay,
    builder: (column) => ColumnFilters(column),
  );
}

class $$QuranMemoCardsTableOrderingComposer
    extends Composer<_$AppDatabase, $QuranMemoCardsTable> {
  $$QuranMemoCardsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get surah => $composableBuilder(
    column: $table.surah,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fromAyah => $composableBuilder(
    column: $table.fromAyah,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get toAyah => $composableBuilder(
    column: $table.toAyah,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get step => $composableBuilder(
    column: $table.step,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dueDay => $composableBuilder(
    column: $table.dueDay,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$QuranMemoCardsTableAnnotationComposer
    extends Composer<_$AppDatabase, $QuranMemoCardsTable> {
  $$QuranMemoCardsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get surah =>
      $composableBuilder(column: $table.surah, builder: (column) => column);

  GeneratedColumn<int> get fromAyah =>
      $composableBuilder(column: $table.fromAyah, builder: (column) => column);

  GeneratedColumn<int> get toAyah =>
      $composableBuilder(column: $table.toAyah, builder: (column) => column);

  GeneratedColumn<int> get step =>
      $composableBuilder(column: $table.step, builder: (column) => column);

  GeneratedColumn<String> get dueDay =>
      $composableBuilder(column: $table.dueDay, builder: (column) => column);
}

class $$QuranMemoCardsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $QuranMemoCardsTable,
          QuranMemoCard,
          $$QuranMemoCardsTableFilterComposer,
          $$QuranMemoCardsTableOrderingComposer,
          $$QuranMemoCardsTableAnnotationComposer,
          $$QuranMemoCardsTableCreateCompanionBuilder,
          $$QuranMemoCardsTableUpdateCompanionBuilder,
          (
            QuranMemoCard,
            BaseReferences<_$AppDatabase, $QuranMemoCardsTable, QuranMemoCard>,
          ),
          QuranMemoCard,
          PrefetchHooks Function()
        > {
  $$QuranMemoCardsTableTableManager(
    _$AppDatabase db,
    $QuranMemoCardsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$QuranMemoCardsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$QuranMemoCardsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$QuranMemoCardsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> surah = const Value.absent(),
                Value<int> fromAyah = const Value.absent(),
                Value<int> toAyah = const Value.absent(),
                Value<int> step = const Value.absent(),
                Value<String> dueDay = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => QuranMemoCardsCompanion(
                surah: surah,
                fromAyah: fromAyah,
                toAyah: toAyah,
                step: step,
                dueDay: dueDay,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int surah,
                required int fromAyah,
                required int toAyah,
                Value<int> step = const Value.absent(),
                required String dueDay,
                Value<int> rowid = const Value.absent(),
              }) => QuranMemoCardsCompanion.insert(
                surah: surah,
                fromAyah: fromAyah,
                toAyah: toAyah,
                step: step,
                dueDay: dueDay,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$QuranMemoCardsTable, QuranMemoCard>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $QuranMemoCardsTable,
                    QuranMemoCard
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$QuranMemoCardsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $QuranMemoCardsTable,
      QuranMemoCard,
      $$QuranMemoCardsTableFilterComposer,
      $$QuranMemoCardsTableOrderingComposer,
      $$QuranMemoCardsTableAnnotationComposer,
      $$QuranMemoCardsTableCreateCompanionBuilder,
      $$QuranMemoCardsTableUpdateCompanionBuilder,
      (
        QuranMemoCard,
        BaseReferences<_$AppDatabase, $QuranMemoCardsTable, QuranMemoCard>,
      ),
      QuranMemoCard,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$SessionsTableTableManager get sessions =>
      $$SessionsTableTableManager(_db, _db.sessions);
  $$CountsTableTableManager get counts =>
      $$CountsTableTableManager(_db, _db.counts);
  $$FavoritesTableTableManager get favorites =>
      $$FavoritesTableTableManager(_db, _db.favorites);
  $$MemoCardsTableTableManager get memoCards =>
      $$MemoCardsTableTableManager(_db, _db.memoCards);
  $$TasbihEntriesTableTableManager get tasbihEntries =>
      $$TasbihEntriesTableTableManager(_db, _db.tasbihEntries);
  $$KeyValuesTableTableManager get keyValues =>
      $$KeyValuesTableTableManager(_db, _db.keyValues);
  $$MyWirdItemsTableTableManager get myWirdItems =>
      $$MyWirdItemsTableTableManager(_db, _db.myWirdItems);
  $$MyWirdDaysTableTableManager get myWirdDays =>
      $$MyWirdDaysTableTableManager(_db, _db.myWirdDays);
  $$MyWirdCountsTableTableManager get myWirdCounts =>
      $$MyWirdCountsTableTableManager(_db, _db.myWirdCounts);
  $$QuranBookmarksTableTableManager get quranBookmarks =>
      $$QuranBookmarksTableTableManager(_db, _db.quranBookmarks);
  $$QuranReadingDaysTableTableManager get quranReadingDays =>
      $$QuranReadingDaysTableTableManager(_db, _db.quranReadingDays);
  $$KhatmasTableTableManager get khatmas =>
      $$KhatmasTableTableManager(_db, _db.khatmas);
  $$QuranMemoCardsTableTableManager get quranMemoCards =>
      $$QuranMemoCardsTableTableManager(_db, _db.quranMemoCards);
}
