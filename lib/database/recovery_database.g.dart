// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'recovery_database.dart';

// ignore_for_file: type=lint
class $ProfilesTable extends Profiles with TableInfo<$ProfilesTable, Profile> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ProfilesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _anonymousUsernameMeta = const VerificationMeta(
    'anonymousUsername',
  );
  @override
  late final GeneratedColumn<String> anonymousUsername =
      GeneratedColumn<String>(
        'anonymous_username',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _biometricLockEnabledMeta =
      const VerificationMeta('biometricLockEnabled');
  @override
  late final GeneratedColumn<bool> biometricLockEnabled = GeneratedColumn<bool>(
    'biometric_lock_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("biometric_lock_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _selectedGoalsMeta = const VerificationMeta(
    'selectedGoals',
  );
  @override
  late final GeneratedColumn<String> selectedGoals = GeneratedColumn<String>(
    'selected_goals',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _activePathsMeta = const VerificationMeta(
    'activePaths',
  );
  @override
  late final GeneratedColumn<String> activePaths = GeneratedColumn<String>(
    'active_paths',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _selectedValuesMeta = const VerificationMeta(
    'selectedValues',
  );
  @override
  late final GeneratedColumn<String> selectedValues = GeneratedColumn<String>(
    'selected_values',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sponsorPhoneMeta = const VerificationMeta(
    'sponsorPhone',
  );
  @override
  late final GeneratedColumn<String> sponsorPhone = GeneratedColumn<String>(
    'sponsor_phone',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _customHelpPhoneMeta = const VerificationMeta(
    'customHelpPhone',
  );
  @override
  late final GeneratedColumn<String> customHelpPhone = GeneratedColumn<String>(
    'custom_help_phone',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _personalityJsonMeta = const VerificationMeta(
    'personalityJson',
  );
  @override
  late final GeneratedColumn<String> personalityJson = GeneratedColumn<String>(
    'personality_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    anonymousUsername,
    createdAt,
    biometricLockEnabled,
    selectedGoals,
    activePaths,
    selectedValues,
    sponsorPhone,
    customHelpPhone,
    personalityJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'profiles';
  @override
  VerificationContext validateIntegrity(
    Insertable<Profile> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('anonymous_username')) {
      context.handle(
        _anonymousUsernameMeta,
        anonymousUsername.isAcceptableOrUnknown(
          data['anonymous_username']!,
          _anonymousUsernameMeta,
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
    if (data.containsKey('biometric_lock_enabled')) {
      context.handle(
        _biometricLockEnabledMeta,
        biometricLockEnabled.isAcceptableOrUnknown(
          data['biometric_lock_enabled']!,
          _biometricLockEnabledMeta,
        ),
      );
    }
    if (data.containsKey('selected_goals')) {
      context.handle(
        _selectedGoalsMeta,
        selectedGoals.isAcceptableOrUnknown(
          data['selected_goals']!,
          _selectedGoalsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_selectedGoalsMeta);
    }
    if (data.containsKey('active_paths')) {
      context.handle(
        _activePathsMeta,
        activePaths.isAcceptableOrUnknown(
          data['active_paths']!,
          _activePathsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_activePathsMeta);
    }
    if (data.containsKey('selected_values')) {
      context.handle(
        _selectedValuesMeta,
        selectedValues.isAcceptableOrUnknown(
          data['selected_values']!,
          _selectedValuesMeta,
        ),
      );
    }
    if (data.containsKey('sponsor_phone')) {
      context.handle(
        _sponsorPhoneMeta,
        sponsorPhone.isAcceptableOrUnknown(
          data['sponsor_phone']!,
          _sponsorPhoneMeta,
        ),
      );
    }
    if (data.containsKey('custom_help_phone')) {
      context.handle(
        _customHelpPhoneMeta,
        customHelpPhone.isAcceptableOrUnknown(
          data['custom_help_phone']!,
          _customHelpPhoneMeta,
        ),
      );
    }
    if (data.containsKey('personality_json')) {
      context.handle(
        _personalityJsonMeta,
        personalityJson.isAcceptableOrUnknown(
          data['personality_json']!,
          _personalityJsonMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Profile map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Profile(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      anonymousUsername: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}anonymous_username'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      biometricLockEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}biometric_lock_enabled'],
      )!,
      selectedGoals: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}selected_goals'],
      )!,
      activePaths: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}active_paths'],
      )!,
      selectedValues: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}selected_values'],
      ),
      sponsorPhone: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sponsor_phone'],
      ),
      customHelpPhone: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}custom_help_phone'],
      ),
      personalityJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}personality_json'],
      ),
    );
  }

  @override
  $ProfilesTable createAlias(String alias) {
    return $ProfilesTable(attachedDatabase, alias);
  }
}

class Profile extends DataClass implements Insertable<Profile> {
  final String id;
  final String? anonymousUsername;
  final int createdAt;
  final bool biometricLockEnabled;
  final String selectedGoals;
  final String activePaths;
  final String? selectedValues;
  final String? sponsorPhone;
  final String? customHelpPhone;
  final String? personalityJson;
  const Profile({
    required this.id,
    this.anonymousUsername,
    required this.createdAt,
    required this.biometricLockEnabled,
    required this.selectedGoals,
    required this.activePaths,
    this.selectedValues,
    this.sponsorPhone,
    this.customHelpPhone,
    this.personalityJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || anonymousUsername != null) {
      map['anonymous_username'] = Variable<String>(anonymousUsername);
    }
    map['created_at'] = Variable<int>(createdAt);
    map['biometric_lock_enabled'] = Variable<bool>(biometricLockEnabled);
    map['selected_goals'] = Variable<String>(selectedGoals);
    map['active_paths'] = Variable<String>(activePaths);
    if (!nullToAbsent || selectedValues != null) {
      map['selected_values'] = Variable<String>(selectedValues);
    }
    if (!nullToAbsent || sponsorPhone != null) {
      map['sponsor_phone'] = Variable<String>(sponsorPhone);
    }
    if (!nullToAbsent || customHelpPhone != null) {
      map['custom_help_phone'] = Variable<String>(customHelpPhone);
    }
    if (!nullToAbsent || personalityJson != null) {
      map['personality_json'] = Variable<String>(personalityJson);
    }
    return map;
  }

  ProfilesCompanion toCompanion(bool nullToAbsent) {
    return ProfilesCompanion(
      id: Value(id),
      anonymousUsername: anonymousUsername == null && nullToAbsent
          ? const Value.absent()
          : Value(anonymousUsername),
      createdAt: Value(createdAt),
      biometricLockEnabled: Value(biometricLockEnabled),
      selectedGoals: Value(selectedGoals),
      activePaths: Value(activePaths),
      selectedValues: selectedValues == null && nullToAbsent
          ? const Value.absent()
          : Value(selectedValues),
      sponsorPhone: sponsorPhone == null && nullToAbsent
          ? const Value.absent()
          : Value(sponsorPhone),
      customHelpPhone: customHelpPhone == null && nullToAbsent
          ? const Value.absent()
          : Value(customHelpPhone),
      personalityJson: personalityJson == null && nullToAbsent
          ? const Value.absent()
          : Value(personalityJson),
    );
  }

  factory Profile.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Profile(
      id: serializer.fromJson<String>(json['id']),
      anonymousUsername: serializer.fromJson<String?>(
        json['anonymousUsername'],
      ),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      biometricLockEnabled: serializer.fromJson<bool>(
        json['biometricLockEnabled'],
      ),
      selectedGoals: serializer.fromJson<String>(json['selectedGoals']),
      activePaths: serializer.fromJson<String>(json['activePaths']),
      selectedValues: serializer.fromJson<String?>(json['selectedValues']),
      sponsorPhone: serializer.fromJson<String?>(json['sponsorPhone']),
      customHelpPhone: serializer.fromJson<String?>(json['customHelpPhone']),
      personalityJson: serializer.fromJson<String?>(json['personalityJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'anonymousUsername': serializer.toJson<String?>(anonymousUsername),
      'createdAt': serializer.toJson<int>(createdAt),
      'biometricLockEnabled': serializer.toJson<bool>(biometricLockEnabled),
      'selectedGoals': serializer.toJson<String>(selectedGoals),
      'activePaths': serializer.toJson<String>(activePaths),
      'selectedValues': serializer.toJson<String?>(selectedValues),
      'sponsorPhone': serializer.toJson<String?>(sponsorPhone),
      'customHelpPhone': serializer.toJson<String?>(customHelpPhone),
      'personalityJson': serializer.toJson<String?>(personalityJson),
    };
  }

  Profile copyWith({
    String? id,
    Value<String?> anonymousUsername = const Value.absent(),
    int? createdAt,
    bool? biometricLockEnabled,
    String? selectedGoals,
    String? activePaths,
    Value<String?> selectedValues = const Value.absent(),
    Value<String?> sponsorPhone = const Value.absent(),
    Value<String?> customHelpPhone = const Value.absent(),
    Value<String?> personalityJson = const Value.absent(),
  }) => Profile(
    id: id ?? this.id,
    anonymousUsername: anonymousUsername.present
        ? anonymousUsername.value
        : this.anonymousUsername,
    createdAt: createdAt ?? this.createdAt,
    biometricLockEnabled: biometricLockEnabled ?? this.biometricLockEnabled,
    selectedGoals: selectedGoals ?? this.selectedGoals,
    activePaths: activePaths ?? this.activePaths,
    selectedValues: selectedValues.present
        ? selectedValues.value
        : this.selectedValues,
    sponsorPhone: sponsorPhone.present ? sponsorPhone.value : this.sponsorPhone,
    customHelpPhone: customHelpPhone.present
        ? customHelpPhone.value
        : this.customHelpPhone,
    personalityJson: personalityJson.present
        ? personalityJson.value
        : this.personalityJson,
  );
  Profile copyWithCompanion(ProfilesCompanion data) {
    return Profile(
      id: data.id.present ? data.id.value : this.id,
      anonymousUsername: data.anonymousUsername.present
          ? data.anonymousUsername.value
          : this.anonymousUsername,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      biometricLockEnabled: data.biometricLockEnabled.present
          ? data.biometricLockEnabled.value
          : this.biometricLockEnabled,
      selectedGoals: data.selectedGoals.present
          ? data.selectedGoals.value
          : this.selectedGoals,
      activePaths: data.activePaths.present
          ? data.activePaths.value
          : this.activePaths,
      selectedValues: data.selectedValues.present
          ? data.selectedValues.value
          : this.selectedValues,
      sponsorPhone: data.sponsorPhone.present
          ? data.sponsorPhone.value
          : this.sponsorPhone,
      customHelpPhone: data.customHelpPhone.present
          ? data.customHelpPhone.value
          : this.customHelpPhone,
      personalityJson: data.personalityJson.present
          ? data.personalityJson.value
          : this.personalityJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Profile(')
          ..write('id: $id, ')
          ..write('anonymousUsername: $anonymousUsername, ')
          ..write('createdAt: $createdAt, ')
          ..write('biometricLockEnabled: $biometricLockEnabled, ')
          ..write('selectedGoals: $selectedGoals, ')
          ..write('activePaths: $activePaths, ')
          ..write('selectedValues: $selectedValues, ')
          ..write('sponsorPhone: $sponsorPhone, ')
          ..write('customHelpPhone: $customHelpPhone, ')
          ..write('personalityJson: $personalityJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    anonymousUsername,
    createdAt,
    biometricLockEnabled,
    selectedGoals,
    activePaths,
    selectedValues,
    sponsorPhone,
    customHelpPhone,
    personalityJson,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Profile &&
          other.id == this.id &&
          other.anonymousUsername == this.anonymousUsername &&
          other.createdAt == this.createdAt &&
          other.biometricLockEnabled == this.biometricLockEnabled &&
          other.selectedGoals == this.selectedGoals &&
          other.activePaths == this.activePaths &&
          other.selectedValues == this.selectedValues &&
          other.sponsorPhone == this.sponsorPhone &&
          other.customHelpPhone == this.customHelpPhone &&
          other.personalityJson == this.personalityJson);
}

class ProfilesCompanion extends UpdateCompanion<Profile> {
  final Value<String> id;
  final Value<String?> anonymousUsername;
  final Value<int> createdAt;
  final Value<bool> biometricLockEnabled;
  final Value<String> selectedGoals;
  final Value<String> activePaths;
  final Value<String?> selectedValues;
  final Value<String?> sponsorPhone;
  final Value<String?> customHelpPhone;
  final Value<String?> personalityJson;
  final Value<int> rowid;
  const ProfilesCompanion({
    this.id = const Value.absent(),
    this.anonymousUsername = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.biometricLockEnabled = const Value.absent(),
    this.selectedGoals = const Value.absent(),
    this.activePaths = const Value.absent(),
    this.selectedValues = const Value.absent(),
    this.sponsorPhone = const Value.absent(),
    this.customHelpPhone = const Value.absent(),
    this.personalityJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ProfilesCompanion.insert({
    required String id,
    this.anonymousUsername = const Value.absent(),
    required int createdAt,
    this.biometricLockEnabled = const Value.absent(),
    required String selectedGoals,
    required String activePaths,
    this.selectedValues = const Value.absent(),
    this.sponsorPhone = const Value.absent(),
    this.customHelpPhone = const Value.absent(),
    this.personalityJson = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       createdAt = Value(createdAt),
       selectedGoals = Value(selectedGoals),
       activePaths = Value(activePaths);
  static Insertable<Profile> custom({
    Expression<String>? id,
    Expression<String>? anonymousUsername,
    Expression<int>? createdAt,
    Expression<bool>? biometricLockEnabled,
    Expression<String>? selectedGoals,
    Expression<String>? activePaths,
    Expression<String>? selectedValues,
    Expression<String>? sponsorPhone,
    Expression<String>? customHelpPhone,
    Expression<String>? personalityJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (anonymousUsername != null) 'anonymous_username': anonymousUsername,
      if (createdAt != null) 'created_at': createdAt,
      if (biometricLockEnabled != null)
        'biometric_lock_enabled': biometricLockEnabled,
      if (selectedGoals != null) 'selected_goals': selectedGoals,
      if (activePaths != null) 'active_paths': activePaths,
      if (selectedValues != null) 'selected_values': selectedValues,
      if (sponsorPhone != null) 'sponsor_phone': sponsorPhone,
      if (customHelpPhone != null) 'custom_help_phone': customHelpPhone,
      if (personalityJson != null) 'personality_json': personalityJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ProfilesCompanion copyWith({
    Value<String>? id,
    Value<String?>? anonymousUsername,
    Value<int>? createdAt,
    Value<bool>? biometricLockEnabled,
    Value<String>? selectedGoals,
    Value<String>? activePaths,
    Value<String?>? selectedValues,
    Value<String?>? sponsorPhone,
    Value<String?>? customHelpPhone,
    Value<String?>? personalityJson,
    Value<int>? rowid,
  }) {
    return ProfilesCompanion(
      id: id ?? this.id,
      anonymousUsername: anonymousUsername ?? this.anonymousUsername,
      createdAt: createdAt ?? this.createdAt,
      biometricLockEnabled: biometricLockEnabled ?? this.biometricLockEnabled,
      selectedGoals: selectedGoals ?? this.selectedGoals,
      activePaths: activePaths ?? this.activePaths,
      selectedValues: selectedValues ?? this.selectedValues,
      sponsorPhone: sponsorPhone ?? this.sponsorPhone,
      customHelpPhone: customHelpPhone ?? this.customHelpPhone,
      personalityJson: personalityJson ?? this.personalityJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (anonymousUsername.present) {
      map['anonymous_username'] = Variable<String>(anonymousUsername.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (biometricLockEnabled.present) {
      map['biometric_lock_enabled'] = Variable<bool>(
        biometricLockEnabled.value,
      );
    }
    if (selectedGoals.present) {
      map['selected_goals'] = Variable<String>(selectedGoals.value);
    }
    if (activePaths.present) {
      map['active_paths'] = Variable<String>(activePaths.value);
    }
    if (selectedValues.present) {
      map['selected_values'] = Variable<String>(selectedValues.value);
    }
    if (sponsorPhone.present) {
      map['sponsor_phone'] = Variable<String>(sponsorPhone.value);
    }
    if (customHelpPhone.present) {
      map['custom_help_phone'] = Variable<String>(customHelpPhone.value);
    }
    if (personalityJson.present) {
      map['personality_json'] = Variable<String>(personalityJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProfilesCompanion(')
          ..write('id: $id, ')
          ..write('anonymousUsername: $anonymousUsername, ')
          ..write('createdAt: $createdAt, ')
          ..write('biometricLockEnabled: $biometricLockEnabled, ')
          ..write('selectedGoals: $selectedGoals, ')
          ..write('activePaths: $activePaths, ')
          ..write('selectedValues: $selectedValues, ')
          ..write('sponsorPhone: $sponsorPhone, ')
          ..write('customHelpPhone: $customHelpPhone, ')
          ..write('personalityJson: $personalityJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CountersTable extends Counters with TableInfo<$CountersTable, Counter> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CountersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _labelMeta = const VerificationMeta('label');
  @override
  late final GeneratedColumn<String> label = GeneratedColumn<String>(
    'label',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startDateTimeMeta = const VerificationMeta(
    'startDateTime',
  );
  @override
  late final GeneratedColumn<int> startDateTime = GeneratedColumn<int>(
    'start_date_time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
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
  static const VerificationMeta _dailyCostMeta = const VerificationMeta(
    'dailyCost',
  );
  @override
  late final GeneratedColumn<double> dailyCost = GeneratedColumn<double>(
    'daily_cost',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0.0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    label,
    startDateTime,
    isActive,
    dailyCost,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'counters';
  @override
  VerificationContext validateIntegrity(
    Insertable<Counter> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('label')) {
      context.handle(
        _labelMeta,
        label.isAcceptableOrUnknown(data['label']!, _labelMeta),
      );
    } else if (isInserting) {
      context.missing(_labelMeta);
    }
    if (data.containsKey('start_date_time')) {
      context.handle(
        _startDateTimeMeta,
        startDateTime.isAcceptableOrUnknown(
          data['start_date_time']!,
          _startDateTimeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_startDateTimeMeta);
    }
    if (data.containsKey('is_active')) {
      context.handle(
        _isActiveMeta,
        isActive.isAcceptableOrUnknown(data['is_active']!, _isActiveMeta),
      );
    }
    if (data.containsKey('daily_cost')) {
      context.handle(
        _dailyCostMeta,
        dailyCost.isAcceptableOrUnknown(data['daily_cost']!, _dailyCostMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Counter map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Counter(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      label: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}label'],
      )!,
      startDateTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}start_date_time'],
      )!,
      isActive: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_active'],
      )!,
      dailyCost: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}daily_cost'],
      )!,
    );
  }

  @override
  $CountersTable createAlias(String alias) {
    return $CountersTable(attachedDatabase, alias);
  }
}

class Counter extends DataClass implements Insertable<Counter> {
  final String id;
  final String label;
  final int startDateTime;
  final bool isActive;
  final double dailyCost;
  const Counter({
    required this.id,
    required this.label,
    required this.startDateTime,
    required this.isActive,
    required this.dailyCost,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['label'] = Variable<String>(label);
    map['start_date_time'] = Variable<int>(startDateTime);
    map['is_active'] = Variable<bool>(isActive);
    map['daily_cost'] = Variable<double>(dailyCost);
    return map;
  }

  CountersCompanion toCompanion(bool nullToAbsent) {
    return CountersCompanion(
      id: Value(id),
      label: Value(label),
      startDateTime: Value(startDateTime),
      isActive: Value(isActive),
      dailyCost: Value(dailyCost),
    );
  }

  factory Counter.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Counter(
      id: serializer.fromJson<String>(json['id']),
      label: serializer.fromJson<String>(json['label']),
      startDateTime: serializer.fromJson<int>(json['startDateTime']),
      isActive: serializer.fromJson<bool>(json['isActive']),
      dailyCost: serializer.fromJson<double>(json['dailyCost']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'label': serializer.toJson<String>(label),
      'startDateTime': serializer.toJson<int>(startDateTime),
      'isActive': serializer.toJson<bool>(isActive),
      'dailyCost': serializer.toJson<double>(dailyCost),
    };
  }

  Counter copyWith({
    String? id,
    String? label,
    int? startDateTime,
    bool? isActive,
    double? dailyCost,
  }) => Counter(
    id: id ?? this.id,
    label: label ?? this.label,
    startDateTime: startDateTime ?? this.startDateTime,
    isActive: isActive ?? this.isActive,
    dailyCost: dailyCost ?? this.dailyCost,
  );
  Counter copyWithCompanion(CountersCompanion data) {
    return Counter(
      id: data.id.present ? data.id.value : this.id,
      label: data.label.present ? data.label.value : this.label,
      startDateTime: data.startDateTime.present
          ? data.startDateTime.value
          : this.startDateTime,
      isActive: data.isActive.present ? data.isActive.value : this.isActive,
      dailyCost: data.dailyCost.present ? data.dailyCost.value : this.dailyCost,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Counter(')
          ..write('id: $id, ')
          ..write('label: $label, ')
          ..write('startDateTime: $startDateTime, ')
          ..write('isActive: $isActive, ')
          ..write('dailyCost: $dailyCost')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, label, startDateTime, isActive, dailyCost);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Counter &&
          other.id == this.id &&
          other.label == this.label &&
          other.startDateTime == this.startDateTime &&
          other.isActive == this.isActive &&
          other.dailyCost == this.dailyCost);
}

class CountersCompanion extends UpdateCompanion<Counter> {
  final Value<String> id;
  final Value<String> label;
  final Value<int> startDateTime;
  final Value<bool> isActive;
  final Value<double> dailyCost;
  final Value<int> rowid;
  const CountersCompanion({
    this.id = const Value.absent(),
    this.label = const Value.absent(),
    this.startDateTime = const Value.absent(),
    this.isActive = const Value.absent(),
    this.dailyCost = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CountersCompanion.insert({
    required String id,
    required String label,
    required int startDateTime,
    this.isActive = const Value.absent(),
    this.dailyCost = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       label = Value(label),
       startDateTime = Value(startDateTime);
  static Insertable<Counter> custom({
    Expression<String>? id,
    Expression<String>? label,
    Expression<int>? startDateTime,
    Expression<bool>? isActive,
    Expression<double>? dailyCost,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (label != null) 'label': label,
      if (startDateTime != null) 'start_date_time': startDateTime,
      if (isActive != null) 'is_active': isActive,
      if (dailyCost != null) 'daily_cost': dailyCost,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CountersCompanion copyWith({
    Value<String>? id,
    Value<String>? label,
    Value<int>? startDateTime,
    Value<bool>? isActive,
    Value<double>? dailyCost,
    Value<int>? rowid,
  }) {
    return CountersCompanion(
      id: id ?? this.id,
      label: label ?? this.label,
      startDateTime: startDateTime ?? this.startDateTime,
      isActive: isActive ?? this.isActive,
      dailyCost: dailyCost ?? this.dailyCost,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (label.present) {
      map['label'] = Variable<String>(label.value);
    }
    if (startDateTime.present) {
      map['start_date_time'] = Variable<int>(startDateTime.value);
    }
    if (isActive.present) {
      map['is_active'] = Variable<bool>(isActive.value);
    }
    if (dailyCost.present) {
      map['daily_cost'] = Variable<double>(dailyCost.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CountersCompanion(')
          ..write('id: $id, ')
          ..write('label: $label, ')
          ..write('startDateTime: $startDateTime, ')
          ..write('isActive: $isActive, ')
          ..write('dailyCost: $dailyCost, ')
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
  static const VerificationMeta _timestampMeta = const VerificationMeta(
    'timestamp',
  );
  @override
  late final GeneratedColumn<int> timestamp = GeneratedColumn<int>(
    'timestamp',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _moodRatingMeta = const VerificationMeta(
    'moodRating',
  );
  @override
  late final GeneratedColumn<int> moodRating = GeneratedColumn<int>(
    'mood_rating',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contentEncryptedMeta = const VerificationMeta(
    'contentEncrypted',
  );
  @override
  late final GeneratedColumn<String> contentEncrypted = GeneratedColumn<String>(
    'content_encrypted',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isSyncedToCloudMeta = const VerificationMeta(
    'isSyncedToCloud',
  );
  @override
  late final GeneratedColumn<bool> isSyncedToCloud = GeneratedColumn<bool>(
    'is_synced_to_cloud',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_synced_to_cloud" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _labelsEncryptedMeta = const VerificationMeta(
    'labelsEncrypted',
  );
  @override
  late final GeneratedColumn<String> labelsEncrypted = GeneratedColumn<String>(
    'labels_encrypted',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    timestamp,
    moodRating,
    contentEncrypted,
    isSyncedToCloud,
    labelsEncrypted,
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
    if (data.containsKey('timestamp')) {
      context.handle(
        _timestampMeta,
        timestamp.isAcceptableOrUnknown(data['timestamp']!, _timestampMeta),
      );
    } else if (isInserting) {
      context.missing(_timestampMeta);
    }
    if (data.containsKey('mood_rating')) {
      context.handle(
        _moodRatingMeta,
        moodRating.isAcceptableOrUnknown(data['mood_rating']!, _moodRatingMeta),
      );
    } else if (isInserting) {
      context.missing(_moodRatingMeta);
    }
    if (data.containsKey('content_encrypted')) {
      context.handle(
        _contentEncryptedMeta,
        contentEncrypted.isAcceptableOrUnknown(
          data['content_encrypted']!,
          _contentEncryptedMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_contentEncryptedMeta);
    }
    if (data.containsKey('is_synced_to_cloud')) {
      context.handle(
        _isSyncedToCloudMeta,
        isSyncedToCloud.isAcceptableOrUnknown(
          data['is_synced_to_cloud']!,
          _isSyncedToCloudMeta,
        ),
      );
    }
    if (data.containsKey('labels_encrypted')) {
      context.handle(
        _labelsEncryptedMeta,
        labelsEncrypted.isAcceptableOrUnknown(
          data['labels_encrypted']!,
          _labelsEncryptedMeta,
        ),
      );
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
      timestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}timestamp'],
      )!,
      moodRating: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}mood_rating'],
      )!,
      contentEncrypted: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content_encrypted'],
      )!,
      isSyncedToCloud: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_synced_to_cloud'],
      )!,
      labelsEncrypted: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}labels_encrypted'],
      ),
    );
  }

  @override
  $JournalEntriesTable createAlias(String alias) {
    return $JournalEntriesTable(attachedDatabase, alias);
  }
}

class JournalEntry extends DataClass implements Insertable<JournalEntry> {
  final String id;
  final int timestamp;
  final int moodRating;
  final String contentEncrypted;
  final bool isSyncedToCloud;
  final String? labelsEncrypted;
  const JournalEntry({
    required this.id,
    required this.timestamp,
    required this.moodRating,
    required this.contentEncrypted,
    required this.isSyncedToCloud,
    this.labelsEncrypted,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['timestamp'] = Variable<int>(timestamp);
    map['mood_rating'] = Variable<int>(moodRating);
    map['content_encrypted'] = Variable<String>(contentEncrypted);
    map['is_synced_to_cloud'] = Variable<bool>(isSyncedToCloud);
    if (!nullToAbsent || labelsEncrypted != null) {
      map['labels_encrypted'] = Variable<String>(labelsEncrypted);
    }
    return map;
  }

  JournalEntriesCompanion toCompanion(bool nullToAbsent) {
    return JournalEntriesCompanion(
      id: Value(id),
      timestamp: Value(timestamp),
      moodRating: Value(moodRating),
      contentEncrypted: Value(contentEncrypted),
      isSyncedToCloud: Value(isSyncedToCloud),
      labelsEncrypted: labelsEncrypted == null && nullToAbsent
          ? const Value.absent()
          : Value(labelsEncrypted),
    );
  }

  factory JournalEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return JournalEntry(
      id: serializer.fromJson<String>(json['id']),
      timestamp: serializer.fromJson<int>(json['timestamp']),
      moodRating: serializer.fromJson<int>(json['moodRating']),
      contentEncrypted: serializer.fromJson<String>(json['contentEncrypted']),
      isSyncedToCloud: serializer.fromJson<bool>(json['isSyncedToCloud']),
      labelsEncrypted: serializer.fromJson<String?>(json['labelsEncrypted']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'timestamp': serializer.toJson<int>(timestamp),
      'moodRating': serializer.toJson<int>(moodRating),
      'contentEncrypted': serializer.toJson<String>(contentEncrypted),
      'isSyncedToCloud': serializer.toJson<bool>(isSyncedToCloud),
      'labelsEncrypted': serializer.toJson<String?>(labelsEncrypted),
    };
  }

  JournalEntry copyWith({
    String? id,
    int? timestamp,
    int? moodRating,
    String? contentEncrypted,
    bool? isSyncedToCloud,
    Value<String?> labelsEncrypted = const Value.absent(),
  }) => JournalEntry(
    id: id ?? this.id,
    timestamp: timestamp ?? this.timestamp,
    moodRating: moodRating ?? this.moodRating,
    contentEncrypted: contentEncrypted ?? this.contentEncrypted,
    isSyncedToCloud: isSyncedToCloud ?? this.isSyncedToCloud,
    labelsEncrypted: labelsEncrypted.present
        ? labelsEncrypted.value
        : this.labelsEncrypted,
  );
  JournalEntry copyWithCompanion(JournalEntriesCompanion data) {
    return JournalEntry(
      id: data.id.present ? data.id.value : this.id,
      timestamp: data.timestamp.present ? data.timestamp.value : this.timestamp,
      moodRating: data.moodRating.present
          ? data.moodRating.value
          : this.moodRating,
      contentEncrypted: data.contentEncrypted.present
          ? data.contentEncrypted.value
          : this.contentEncrypted,
      isSyncedToCloud: data.isSyncedToCloud.present
          ? data.isSyncedToCloud.value
          : this.isSyncedToCloud,
      labelsEncrypted: data.labelsEncrypted.present
          ? data.labelsEncrypted.value
          : this.labelsEncrypted,
    );
  }

  @override
  String toString() {
    return (StringBuffer('JournalEntry(')
          ..write('id: $id, ')
          ..write('timestamp: $timestamp, ')
          ..write('moodRating: $moodRating, ')
          ..write('contentEncrypted: $contentEncrypted, ')
          ..write('isSyncedToCloud: $isSyncedToCloud, ')
          ..write('labelsEncrypted: $labelsEncrypted')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    timestamp,
    moodRating,
    contentEncrypted,
    isSyncedToCloud,
    labelsEncrypted,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is JournalEntry &&
          other.id == this.id &&
          other.timestamp == this.timestamp &&
          other.moodRating == this.moodRating &&
          other.contentEncrypted == this.contentEncrypted &&
          other.isSyncedToCloud == this.isSyncedToCloud &&
          other.labelsEncrypted == this.labelsEncrypted);
}

class JournalEntriesCompanion extends UpdateCompanion<JournalEntry> {
  final Value<String> id;
  final Value<int> timestamp;
  final Value<int> moodRating;
  final Value<String> contentEncrypted;
  final Value<bool> isSyncedToCloud;
  final Value<String?> labelsEncrypted;
  final Value<int> rowid;
  const JournalEntriesCompanion({
    this.id = const Value.absent(),
    this.timestamp = const Value.absent(),
    this.moodRating = const Value.absent(),
    this.contentEncrypted = const Value.absent(),
    this.isSyncedToCloud = const Value.absent(),
    this.labelsEncrypted = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  JournalEntriesCompanion.insert({
    required String id,
    required int timestamp,
    required int moodRating,
    required String contentEncrypted,
    this.isSyncedToCloud = const Value.absent(),
    this.labelsEncrypted = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       timestamp = Value(timestamp),
       moodRating = Value(moodRating),
       contentEncrypted = Value(contentEncrypted);
  static Insertable<JournalEntry> custom({
    Expression<String>? id,
    Expression<int>? timestamp,
    Expression<int>? moodRating,
    Expression<String>? contentEncrypted,
    Expression<bool>? isSyncedToCloud,
    Expression<String>? labelsEncrypted,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (timestamp != null) 'timestamp': timestamp,
      if (moodRating != null) 'mood_rating': moodRating,
      if (contentEncrypted != null) 'content_encrypted': contentEncrypted,
      if (isSyncedToCloud != null) 'is_synced_to_cloud': isSyncedToCloud,
      if (labelsEncrypted != null) 'labels_encrypted': labelsEncrypted,
      if (rowid != null) 'rowid': rowid,
    });
  }

  JournalEntriesCompanion copyWith({
    Value<String>? id,
    Value<int>? timestamp,
    Value<int>? moodRating,
    Value<String>? contentEncrypted,
    Value<bool>? isSyncedToCloud,
    Value<String?>? labelsEncrypted,
    Value<int>? rowid,
  }) {
    return JournalEntriesCompanion(
      id: id ?? this.id,
      timestamp: timestamp ?? this.timestamp,
      moodRating: moodRating ?? this.moodRating,
      contentEncrypted: contentEncrypted ?? this.contentEncrypted,
      isSyncedToCloud: isSyncedToCloud ?? this.isSyncedToCloud,
      labelsEncrypted: labelsEncrypted ?? this.labelsEncrypted,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (timestamp.present) {
      map['timestamp'] = Variable<int>(timestamp.value);
    }
    if (moodRating.present) {
      map['mood_rating'] = Variable<int>(moodRating.value);
    }
    if (contentEncrypted.present) {
      map['content_encrypted'] = Variable<String>(contentEncrypted.value);
    }
    if (isSyncedToCloud.present) {
      map['is_synced_to_cloud'] = Variable<bool>(isSyncedToCloud.value);
    }
    if (labelsEncrypted.present) {
      map['labels_encrypted'] = Variable<String>(labelsEncrypted.value);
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
          ..write('timestamp: $timestamp, ')
          ..write('moodRating: $moodRating, ')
          ..write('contentEncrypted: $contentEncrypted, ')
          ..write('isSyncedToCloud: $isSyncedToCloud, ')
          ..write('labelsEncrypted: $labelsEncrypted, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ConstellationPointsTable extends ConstellationPoints
    with TableInfo<$ConstellationPointsTable, ConstellationPoint> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ConstellationPointsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
  static const VerificationMeta _timestampMeta = const VerificationMeta(
    'timestamp',
  );
  @override
  late final GeneratedColumn<int> timestamp = GeneratedColumn<int>(
    'timestamp',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _positionXMeta = const VerificationMeta(
    'positionX',
  );
  @override
  late final GeneratedColumn<double> positionX = GeneratedColumn<double>(
    'position_x',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _positionYMeta = const VerificationMeta(
    'positionY',
  );
  @override
  late final GeneratedColumn<double> positionY = GeneratedColumn<double>(
    'position_y',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    title,
    category,
    timestamp,
    positionX,
    positionY,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'constellation_points';
  @override
  VerificationContext validateIntegrity(
    Insertable<ConstellationPoint> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('timestamp')) {
      context.handle(
        _timestampMeta,
        timestamp.isAcceptableOrUnknown(data['timestamp']!, _timestampMeta),
      );
    } else if (isInserting) {
      context.missing(_timestampMeta);
    }
    if (data.containsKey('position_x')) {
      context.handle(
        _positionXMeta,
        positionX.isAcceptableOrUnknown(data['position_x']!, _positionXMeta),
      );
    } else if (isInserting) {
      context.missing(_positionXMeta);
    }
    if (data.containsKey('position_y')) {
      context.handle(
        _positionYMeta,
        positionY.isAcceptableOrUnknown(data['position_y']!, _positionYMeta),
      );
    } else if (isInserting) {
      context.missing(_positionYMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ConstellationPoint map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ConstellationPoint(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      timestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}timestamp'],
      )!,
      positionX: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}position_x'],
      )!,
      positionY: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}position_y'],
      )!,
    );
  }

  @override
  $ConstellationPointsTable createAlias(String alias) {
    return $ConstellationPointsTable(attachedDatabase, alias);
  }
}

class ConstellationPoint extends DataClass
    implements Insertable<ConstellationPoint> {
  final String id;
  final String title;
  final String category;
  final int timestamp;
  final double positionX;
  final double positionY;
  const ConstellationPoint({
    required this.id,
    required this.title,
    required this.category,
    required this.timestamp,
    required this.positionX,
    required this.positionY,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['title'] = Variable<String>(title);
    map['category'] = Variable<String>(category);
    map['timestamp'] = Variable<int>(timestamp);
    map['position_x'] = Variable<double>(positionX);
    map['position_y'] = Variable<double>(positionY);
    return map;
  }

  ConstellationPointsCompanion toCompanion(bool nullToAbsent) {
    return ConstellationPointsCompanion(
      id: Value(id),
      title: Value(title),
      category: Value(category),
      timestamp: Value(timestamp),
      positionX: Value(positionX),
      positionY: Value(positionY),
    );
  }

  factory ConstellationPoint.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ConstellationPoint(
      id: serializer.fromJson<String>(json['id']),
      title: serializer.fromJson<String>(json['title']),
      category: serializer.fromJson<String>(json['category']),
      timestamp: serializer.fromJson<int>(json['timestamp']),
      positionX: serializer.fromJson<double>(json['positionX']),
      positionY: serializer.fromJson<double>(json['positionY']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'title': serializer.toJson<String>(title),
      'category': serializer.toJson<String>(category),
      'timestamp': serializer.toJson<int>(timestamp),
      'positionX': serializer.toJson<double>(positionX),
      'positionY': serializer.toJson<double>(positionY),
    };
  }

  ConstellationPoint copyWith({
    String? id,
    String? title,
    String? category,
    int? timestamp,
    double? positionX,
    double? positionY,
  }) => ConstellationPoint(
    id: id ?? this.id,
    title: title ?? this.title,
    category: category ?? this.category,
    timestamp: timestamp ?? this.timestamp,
    positionX: positionX ?? this.positionX,
    positionY: positionY ?? this.positionY,
  );
  ConstellationPoint copyWithCompanion(ConstellationPointsCompanion data) {
    return ConstellationPoint(
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      category: data.category.present ? data.category.value : this.category,
      timestamp: data.timestamp.present ? data.timestamp.value : this.timestamp,
      positionX: data.positionX.present ? data.positionX.value : this.positionX,
      positionY: data.positionY.present ? data.positionY.value : this.positionY,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ConstellationPoint(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('category: $category, ')
          ..write('timestamp: $timestamp, ')
          ..write('positionX: $positionX, ')
          ..write('positionY: $positionY')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, title, category, timestamp, positionX, positionY);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ConstellationPoint &&
          other.id == this.id &&
          other.title == this.title &&
          other.category == this.category &&
          other.timestamp == this.timestamp &&
          other.positionX == this.positionX &&
          other.positionY == this.positionY);
}

class ConstellationPointsCompanion extends UpdateCompanion<ConstellationPoint> {
  final Value<String> id;
  final Value<String> title;
  final Value<String> category;
  final Value<int> timestamp;
  final Value<double> positionX;
  final Value<double> positionY;
  final Value<int> rowid;
  const ConstellationPointsCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.category = const Value.absent(),
    this.timestamp = const Value.absent(),
    this.positionX = const Value.absent(),
    this.positionY = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ConstellationPointsCompanion.insert({
    required String id,
    required String title,
    required String category,
    required int timestamp,
    required double positionX,
    required double positionY,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       title = Value(title),
       category = Value(category),
       timestamp = Value(timestamp),
       positionX = Value(positionX),
       positionY = Value(positionY);
  static Insertable<ConstellationPoint> custom({
    Expression<String>? id,
    Expression<String>? title,
    Expression<String>? category,
    Expression<int>? timestamp,
    Expression<double>? positionX,
    Expression<double>? positionY,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (category != null) 'category': category,
      if (timestamp != null) 'timestamp': timestamp,
      if (positionX != null) 'position_x': positionX,
      if (positionY != null) 'position_y': positionY,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ConstellationPointsCompanion copyWith({
    Value<String>? id,
    Value<String>? title,
    Value<String>? category,
    Value<int>? timestamp,
    Value<double>? positionX,
    Value<double>? positionY,
    Value<int>? rowid,
  }) {
    return ConstellationPointsCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      category: category ?? this.category,
      timestamp: timestamp ?? this.timestamp,
      positionX: positionX ?? this.positionX,
      positionY: positionY ?? this.positionY,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (timestamp.present) {
      map['timestamp'] = Variable<int>(timestamp.value);
    }
    if (positionX.present) {
      map['position_x'] = Variable<double>(positionX.value);
    }
    if (positionY.present) {
      map['position_y'] = Variable<double>(positionY.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ConstellationPointsCompanion(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('category: $category, ')
          ..write('timestamp: $timestamp, ')
          ..write('positionX: $positionX, ')
          ..write('positionY: $positionY, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WeeklyGoalsTable extends WeeklyGoals
    with TableInfo<$WeeklyGoalsTable, WeeklyGoal> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WeeklyGoalsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _targetCountMeta = const VerificationMeta(
    'targetCount',
  );
  @override
  late final GeneratedColumn<int> targetCount = GeneratedColumn<int>(
    'target_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _currentCountMeta = const VerificationMeta(
    'currentCount',
  );
  @override
  late final GeneratedColumn<int> currentCount = GeneratedColumn<int>(
    'current_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isCompletedMeta = const VerificationMeta(
    'isCompleted',
  );
  @override
  late final GeneratedColumn<bool> isCompleted = GeneratedColumn<bool>(
    'is_completed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_completed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    title,
    targetCount,
    currentCount,
    isCompleted,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'weekly_goals';
  @override
  VerificationContext validateIntegrity(
    Insertable<WeeklyGoal> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('target_count')) {
      context.handle(
        _targetCountMeta,
        targetCount.isAcceptableOrUnknown(
          data['target_count']!,
          _targetCountMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_targetCountMeta);
    }
    if (data.containsKey('current_count')) {
      context.handle(
        _currentCountMeta,
        currentCount.isAcceptableOrUnknown(
          data['current_count']!,
          _currentCountMeta,
        ),
      );
    }
    if (data.containsKey('is_completed')) {
      context.handle(
        _isCompletedMeta,
        isCompleted.isAcceptableOrUnknown(
          data['is_completed']!,
          _isCompletedMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  WeeklyGoal map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WeeklyGoal(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      targetCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}target_count'],
      )!,
      currentCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}current_count'],
      )!,
      isCompleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_completed'],
      )!,
    );
  }

  @override
  $WeeklyGoalsTable createAlias(String alias) {
    return $WeeklyGoalsTable(attachedDatabase, alias);
  }
}

class WeeklyGoal extends DataClass implements Insertable<WeeklyGoal> {
  final String id;
  final String title;
  final int targetCount;
  final int currentCount;
  final bool isCompleted;
  const WeeklyGoal({
    required this.id,
    required this.title,
    required this.targetCount,
    required this.currentCount,
    required this.isCompleted,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['title'] = Variable<String>(title);
    map['target_count'] = Variable<int>(targetCount);
    map['current_count'] = Variable<int>(currentCount);
    map['is_completed'] = Variable<bool>(isCompleted);
    return map;
  }

  WeeklyGoalsCompanion toCompanion(bool nullToAbsent) {
    return WeeklyGoalsCompanion(
      id: Value(id),
      title: Value(title),
      targetCount: Value(targetCount),
      currentCount: Value(currentCount),
      isCompleted: Value(isCompleted),
    );
  }

  factory WeeklyGoal.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WeeklyGoal(
      id: serializer.fromJson<String>(json['id']),
      title: serializer.fromJson<String>(json['title']),
      targetCount: serializer.fromJson<int>(json['targetCount']),
      currentCount: serializer.fromJson<int>(json['currentCount']),
      isCompleted: serializer.fromJson<bool>(json['isCompleted']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'title': serializer.toJson<String>(title),
      'targetCount': serializer.toJson<int>(targetCount),
      'currentCount': serializer.toJson<int>(currentCount),
      'isCompleted': serializer.toJson<bool>(isCompleted),
    };
  }

  WeeklyGoal copyWith({
    String? id,
    String? title,
    int? targetCount,
    int? currentCount,
    bool? isCompleted,
  }) => WeeklyGoal(
    id: id ?? this.id,
    title: title ?? this.title,
    targetCount: targetCount ?? this.targetCount,
    currentCount: currentCount ?? this.currentCount,
    isCompleted: isCompleted ?? this.isCompleted,
  );
  WeeklyGoal copyWithCompanion(WeeklyGoalsCompanion data) {
    return WeeklyGoal(
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      targetCount: data.targetCount.present
          ? data.targetCount.value
          : this.targetCount,
      currentCount: data.currentCount.present
          ? data.currentCount.value
          : this.currentCount,
      isCompleted: data.isCompleted.present
          ? data.isCompleted.value
          : this.isCompleted,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WeeklyGoal(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('targetCount: $targetCount, ')
          ..write('currentCount: $currentCount, ')
          ..write('isCompleted: $isCompleted')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, title, targetCount, currentCount, isCompleted);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WeeklyGoal &&
          other.id == this.id &&
          other.title == this.title &&
          other.targetCount == this.targetCount &&
          other.currentCount == this.currentCount &&
          other.isCompleted == this.isCompleted);
}

class WeeklyGoalsCompanion extends UpdateCompanion<WeeklyGoal> {
  final Value<String> id;
  final Value<String> title;
  final Value<int> targetCount;
  final Value<int> currentCount;
  final Value<bool> isCompleted;
  final Value<int> rowid;
  const WeeklyGoalsCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.targetCount = const Value.absent(),
    this.currentCount = const Value.absent(),
    this.isCompleted = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WeeklyGoalsCompanion.insert({
    required String id,
    required String title,
    required int targetCount,
    this.currentCount = const Value.absent(),
    this.isCompleted = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       title = Value(title),
       targetCount = Value(targetCount);
  static Insertable<WeeklyGoal> custom({
    Expression<String>? id,
    Expression<String>? title,
    Expression<int>? targetCount,
    Expression<int>? currentCount,
    Expression<bool>? isCompleted,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (targetCount != null) 'target_count': targetCount,
      if (currentCount != null) 'current_count': currentCount,
      if (isCompleted != null) 'is_completed': isCompleted,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WeeklyGoalsCompanion copyWith({
    Value<String>? id,
    Value<String>? title,
    Value<int>? targetCount,
    Value<int>? currentCount,
    Value<bool>? isCompleted,
    Value<int>? rowid,
  }) {
    return WeeklyGoalsCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      targetCount: targetCount ?? this.targetCount,
      currentCount: currentCount ?? this.currentCount,
      isCompleted: isCompleted ?? this.isCompleted,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (targetCount.present) {
      map['target_count'] = Variable<int>(targetCount.value);
    }
    if (currentCount.present) {
      map['current_count'] = Variable<int>(currentCount.value);
    }
    if (isCompleted.present) {
      map['is_completed'] = Variable<bool>(isCompleted.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WeeklyGoalsCompanion(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('targetCount: $targetCount, ')
          ..write('currentCount: $currentCount, ')
          ..write('isCompleted: $isCompleted, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WellnessCheckInsTable extends WellnessCheckIns
    with TableInfo<$WellnessCheckInsTable, WellnessCheckIn> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WellnessCheckInsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _timestampMeta = const VerificationMeta(
    'timestamp',
  );
  @override
  late final GeneratedColumn<int> timestamp = GeneratedColumn<int>(
    'timestamp',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _spiritualMeta = const VerificationMeta(
    'spiritual',
  );
  @override
  late final GeneratedColumn<double> spiritual = GeneratedColumn<double>(
    'spiritual',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _intellectualMeta = const VerificationMeta(
    'intellectual',
  );
  @override
  late final GeneratedColumn<double> intellectual = GeneratedColumn<double>(
    'intellectual',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _emotionalMeta = const VerificationMeta(
    'emotional',
  );
  @override
  late final GeneratedColumn<double> emotional = GeneratedColumn<double>(
    'emotional',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _physicalMeta = const VerificationMeta(
    'physical',
  );
  @override
  late final GeneratedColumn<double> physical = GeneratedColumn<double>(
    'physical',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _socialMeta = const VerificationMeta('social');
  @override
  late final GeneratedColumn<double> social = GeneratedColumn<double>(
    'social',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _occupationalMeta = const VerificationMeta(
    'occupational',
  );
  @override
  late final GeneratedColumn<double> occupational = GeneratedColumn<double>(
    'occupational',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    timestamp,
    spiritual,
    intellectual,
    emotional,
    physical,
    social,
    occupational,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'wellness_check_ins';
  @override
  VerificationContext validateIntegrity(
    Insertable<WellnessCheckIn> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('timestamp')) {
      context.handle(
        _timestampMeta,
        timestamp.isAcceptableOrUnknown(data['timestamp']!, _timestampMeta),
      );
    } else if (isInserting) {
      context.missing(_timestampMeta);
    }
    if (data.containsKey('spiritual')) {
      context.handle(
        _spiritualMeta,
        spiritual.isAcceptableOrUnknown(data['spiritual']!, _spiritualMeta),
      );
    } else if (isInserting) {
      context.missing(_spiritualMeta);
    }
    if (data.containsKey('intellectual')) {
      context.handle(
        _intellectualMeta,
        intellectual.isAcceptableOrUnknown(
          data['intellectual']!,
          _intellectualMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_intellectualMeta);
    }
    if (data.containsKey('emotional')) {
      context.handle(
        _emotionalMeta,
        emotional.isAcceptableOrUnknown(data['emotional']!, _emotionalMeta),
      );
    } else if (isInserting) {
      context.missing(_emotionalMeta);
    }
    if (data.containsKey('physical')) {
      context.handle(
        _physicalMeta,
        physical.isAcceptableOrUnknown(data['physical']!, _physicalMeta),
      );
    } else if (isInserting) {
      context.missing(_physicalMeta);
    }
    if (data.containsKey('social')) {
      context.handle(
        _socialMeta,
        social.isAcceptableOrUnknown(data['social']!, _socialMeta),
      );
    } else if (isInserting) {
      context.missing(_socialMeta);
    }
    if (data.containsKey('occupational')) {
      context.handle(
        _occupationalMeta,
        occupational.isAcceptableOrUnknown(
          data['occupational']!,
          _occupationalMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_occupationalMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  WellnessCheckIn map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WellnessCheckIn(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      timestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}timestamp'],
      )!,
      spiritual: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}spiritual'],
      )!,
      intellectual: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}intellectual'],
      )!,
      emotional: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}emotional'],
      )!,
      physical: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}physical'],
      )!,
      social: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}social'],
      )!,
      occupational: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}occupational'],
      )!,
    );
  }

  @override
  $WellnessCheckInsTable createAlias(String alias) {
    return $WellnessCheckInsTable(attachedDatabase, alias);
  }
}

class WellnessCheckIn extends DataClass implements Insertable<WellnessCheckIn> {
  final String id;
  final int timestamp;
  final double spiritual;
  final double intellectual;
  final double emotional;
  final double physical;
  final double social;
  final double occupational;
  const WellnessCheckIn({
    required this.id,
    required this.timestamp,
    required this.spiritual,
    required this.intellectual,
    required this.emotional,
    required this.physical,
    required this.social,
    required this.occupational,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['timestamp'] = Variable<int>(timestamp);
    map['spiritual'] = Variable<double>(spiritual);
    map['intellectual'] = Variable<double>(intellectual);
    map['emotional'] = Variable<double>(emotional);
    map['physical'] = Variable<double>(physical);
    map['social'] = Variable<double>(social);
    map['occupational'] = Variable<double>(occupational);
    return map;
  }

  WellnessCheckInsCompanion toCompanion(bool nullToAbsent) {
    return WellnessCheckInsCompanion(
      id: Value(id),
      timestamp: Value(timestamp),
      spiritual: Value(spiritual),
      intellectual: Value(intellectual),
      emotional: Value(emotional),
      physical: Value(physical),
      social: Value(social),
      occupational: Value(occupational),
    );
  }

  factory WellnessCheckIn.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WellnessCheckIn(
      id: serializer.fromJson<String>(json['id']),
      timestamp: serializer.fromJson<int>(json['timestamp']),
      spiritual: serializer.fromJson<double>(json['spiritual']),
      intellectual: serializer.fromJson<double>(json['intellectual']),
      emotional: serializer.fromJson<double>(json['emotional']),
      physical: serializer.fromJson<double>(json['physical']),
      social: serializer.fromJson<double>(json['social']),
      occupational: serializer.fromJson<double>(json['occupational']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'timestamp': serializer.toJson<int>(timestamp),
      'spiritual': serializer.toJson<double>(spiritual),
      'intellectual': serializer.toJson<double>(intellectual),
      'emotional': serializer.toJson<double>(emotional),
      'physical': serializer.toJson<double>(physical),
      'social': serializer.toJson<double>(social),
      'occupational': serializer.toJson<double>(occupational),
    };
  }

  WellnessCheckIn copyWith({
    String? id,
    int? timestamp,
    double? spiritual,
    double? intellectual,
    double? emotional,
    double? physical,
    double? social,
    double? occupational,
  }) => WellnessCheckIn(
    id: id ?? this.id,
    timestamp: timestamp ?? this.timestamp,
    spiritual: spiritual ?? this.spiritual,
    intellectual: intellectual ?? this.intellectual,
    emotional: emotional ?? this.emotional,
    physical: physical ?? this.physical,
    social: social ?? this.social,
    occupational: occupational ?? this.occupational,
  );
  WellnessCheckIn copyWithCompanion(WellnessCheckInsCompanion data) {
    return WellnessCheckIn(
      id: data.id.present ? data.id.value : this.id,
      timestamp: data.timestamp.present ? data.timestamp.value : this.timestamp,
      spiritual: data.spiritual.present ? data.spiritual.value : this.spiritual,
      intellectual: data.intellectual.present
          ? data.intellectual.value
          : this.intellectual,
      emotional: data.emotional.present ? data.emotional.value : this.emotional,
      physical: data.physical.present ? data.physical.value : this.physical,
      social: data.social.present ? data.social.value : this.social,
      occupational: data.occupational.present
          ? data.occupational.value
          : this.occupational,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WellnessCheckIn(')
          ..write('id: $id, ')
          ..write('timestamp: $timestamp, ')
          ..write('spiritual: $spiritual, ')
          ..write('intellectual: $intellectual, ')
          ..write('emotional: $emotional, ')
          ..write('physical: $physical, ')
          ..write('social: $social, ')
          ..write('occupational: $occupational')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    timestamp,
    spiritual,
    intellectual,
    emotional,
    physical,
    social,
    occupational,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WellnessCheckIn &&
          other.id == this.id &&
          other.timestamp == this.timestamp &&
          other.spiritual == this.spiritual &&
          other.intellectual == this.intellectual &&
          other.emotional == this.emotional &&
          other.physical == this.physical &&
          other.social == this.social &&
          other.occupational == this.occupational);
}

class WellnessCheckInsCompanion extends UpdateCompanion<WellnessCheckIn> {
  final Value<String> id;
  final Value<int> timestamp;
  final Value<double> spiritual;
  final Value<double> intellectual;
  final Value<double> emotional;
  final Value<double> physical;
  final Value<double> social;
  final Value<double> occupational;
  final Value<int> rowid;
  const WellnessCheckInsCompanion({
    this.id = const Value.absent(),
    this.timestamp = const Value.absent(),
    this.spiritual = const Value.absent(),
    this.intellectual = const Value.absent(),
    this.emotional = const Value.absent(),
    this.physical = const Value.absent(),
    this.social = const Value.absent(),
    this.occupational = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WellnessCheckInsCompanion.insert({
    required String id,
    required int timestamp,
    required double spiritual,
    required double intellectual,
    required double emotional,
    required double physical,
    required double social,
    required double occupational,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       timestamp = Value(timestamp),
       spiritual = Value(spiritual),
       intellectual = Value(intellectual),
       emotional = Value(emotional),
       physical = Value(physical),
       social = Value(social),
       occupational = Value(occupational);
  static Insertable<WellnessCheckIn> custom({
    Expression<String>? id,
    Expression<int>? timestamp,
    Expression<double>? spiritual,
    Expression<double>? intellectual,
    Expression<double>? emotional,
    Expression<double>? physical,
    Expression<double>? social,
    Expression<double>? occupational,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (timestamp != null) 'timestamp': timestamp,
      if (spiritual != null) 'spiritual': spiritual,
      if (intellectual != null) 'intellectual': intellectual,
      if (emotional != null) 'emotional': emotional,
      if (physical != null) 'physical': physical,
      if (social != null) 'social': social,
      if (occupational != null) 'occupational': occupational,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WellnessCheckInsCompanion copyWith({
    Value<String>? id,
    Value<int>? timestamp,
    Value<double>? spiritual,
    Value<double>? intellectual,
    Value<double>? emotional,
    Value<double>? physical,
    Value<double>? social,
    Value<double>? occupational,
    Value<int>? rowid,
  }) {
    return WellnessCheckInsCompanion(
      id: id ?? this.id,
      timestamp: timestamp ?? this.timestamp,
      spiritual: spiritual ?? this.spiritual,
      intellectual: intellectual ?? this.intellectual,
      emotional: emotional ?? this.emotional,
      physical: physical ?? this.physical,
      social: social ?? this.social,
      occupational: occupational ?? this.occupational,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (timestamp.present) {
      map['timestamp'] = Variable<int>(timestamp.value);
    }
    if (spiritual.present) {
      map['spiritual'] = Variable<double>(spiritual.value);
    }
    if (intellectual.present) {
      map['intellectual'] = Variable<double>(intellectual.value);
    }
    if (emotional.present) {
      map['emotional'] = Variable<double>(emotional.value);
    }
    if (physical.present) {
      map['physical'] = Variable<double>(physical.value);
    }
    if (social.present) {
      map['social'] = Variable<double>(social.value);
    }
    if (occupational.present) {
      map['occupational'] = Variable<double>(occupational.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WellnessCheckInsCompanion(')
          ..write('id: $id, ')
          ..write('timestamp: $timestamp, ')
          ..write('spiritual: $spiritual, ')
          ..write('intellectual: $intellectual, ')
          ..write('emotional: $emotional, ')
          ..write('physical: $physical, ')
          ..write('social: $social, ')
          ..write('occupational: $occupational, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RecoveryPetsTable extends RecoveryPets
    with TableInfo<$RecoveryPetsTable, RecoveryPetRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RecoveryPetsTable(this.attachedDatabase, [this._alias]);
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
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _speciesOrStyleMeta = const VerificationMeta(
    'speciesOrStyle',
  );
  @override
  late final GeneratedColumn<String> speciesOrStyle = GeneratedColumn<String>(
    'species_or_style',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('kin'),
  );
  static const VerificationMeta _energyMeta = const VerificationMeta('energy');
  @override
  late final GeneratedColumn<double> energy = GeneratedColumn<double>(
    'energy',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0.7),
  );
  static const VerificationMeta _bondMeta = const VerificationMeta('bond');
  @override
  late final GeneratedColumn<double> bond = GeneratedColumn<double>(
    'bond',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0.2),
  );
  static const VerificationMeta _moodMeta = const VerificationMeta('mood');
  @override
  late final GeneratedColumn<String> mood = GeneratedColumn<String>(
    'mood',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('hopeful'),
  );
  static const VerificationMeta _sparksMeta = const VerificationMeta('sparks');
  @override
  late final GeneratedColumn<int> sparks = GeneratedColumn<int>(
    'sparks',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(10),
  );
  static const VerificationMeta _unlockedItemsMeta = const VerificationMeta(
    'unlockedItems',
  );
  @override
  late final GeneratedColumn<String> unlockedItems = GeneratedColumn<String>(
    'unlocked_items',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('["starter_glow"]'),
  );
  static const VerificationMeta _equippedOutfitMeta = const VerificationMeta(
    'equippedOutfit',
  );
  @override
  late final GeneratedColumn<String> equippedOutfit = GeneratedColumn<String>(
    'equipped_outfit',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('starter_glow'),
  );
  static const VerificationMeta _lastFedAtMeta = const VerificationMeta(
    'lastFedAt',
  );
  @override
  late final GeneratedColumn<int> lastFedAt = GeneratedColumn<int>(
    'last_fed_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _equippedSlotsJsonMeta = const VerificationMeta(
    'equippedSlotsJson',
  );
  @override
  late final GeneratedColumn<String> equippedSlotsJson =
      GeneratedColumn<String>(
        'equipped_slots_json',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('{}'),
      );
  static const VerificationMeta _pathLevelMeta = const VerificationMeta(
    'pathLevel',
  );
  @override
  late final GeneratedColumn<int> pathLevel = GeneratedColumn<int>(
    'path_level',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _pathXpMeta = const VerificationMeta('pathXp');
  @override
  late final GeneratedColumn<int> pathXp = GeneratedColumn<int>(
    'path_xp',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    speciesOrStyle,
    energy,
    bond,
    mood,
    sparks,
    unlockedItems,
    equippedOutfit,
    lastFedAt,
    createdAt,
    equippedSlotsJson,
    pathLevel,
    pathXp,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'recovery_pets';
  @override
  VerificationContext validateIntegrity(
    Insertable<RecoveryPetRow> instance, {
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
    if (data.containsKey('species_or_style')) {
      context.handle(
        _speciesOrStyleMeta,
        speciesOrStyle.isAcceptableOrUnknown(
          data['species_or_style']!,
          _speciesOrStyleMeta,
        ),
      );
    }
    if (data.containsKey('energy')) {
      context.handle(
        _energyMeta,
        energy.isAcceptableOrUnknown(data['energy']!, _energyMeta),
      );
    }
    if (data.containsKey('bond')) {
      context.handle(
        _bondMeta,
        bond.isAcceptableOrUnknown(data['bond']!, _bondMeta),
      );
    }
    if (data.containsKey('mood')) {
      context.handle(
        _moodMeta,
        mood.isAcceptableOrUnknown(data['mood']!, _moodMeta),
      );
    }
    if (data.containsKey('sparks')) {
      context.handle(
        _sparksMeta,
        sparks.isAcceptableOrUnknown(data['sparks']!, _sparksMeta),
      );
    }
    if (data.containsKey('unlocked_items')) {
      context.handle(
        _unlockedItemsMeta,
        unlockedItems.isAcceptableOrUnknown(
          data['unlocked_items']!,
          _unlockedItemsMeta,
        ),
      );
    }
    if (data.containsKey('equipped_outfit')) {
      context.handle(
        _equippedOutfitMeta,
        equippedOutfit.isAcceptableOrUnknown(
          data['equipped_outfit']!,
          _equippedOutfitMeta,
        ),
      );
    }
    if (data.containsKey('last_fed_at')) {
      context.handle(
        _lastFedAtMeta,
        lastFedAt.isAcceptableOrUnknown(data['last_fed_at']!, _lastFedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_lastFedAtMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('equipped_slots_json')) {
      context.handle(
        _equippedSlotsJsonMeta,
        equippedSlotsJson.isAcceptableOrUnknown(
          data['equipped_slots_json']!,
          _equippedSlotsJsonMeta,
        ),
      );
    }
    if (data.containsKey('path_level')) {
      context.handle(
        _pathLevelMeta,
        pathLevel.isAcceptableOrUnknown(data['path_level']!, _pathLevelMeta),
      );
    }
    if (data.containsKey('path_xp')) {
      context.handle(
        _pathXpMeta,
        pathXp.isAcceptableOrUnknown(data['path_xp']!, _pathXpMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RecoveryPetRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RecoveryPetRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      speciesOrStyle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}species_or_style'],
      )!,
      energy: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}energy'],
      )!,
      bond: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}bond'],
      )!,
      mood: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mood'],
      )!,
      sparks: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sparks'],
      )!,
      unlockedItems: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}unlocked_items'],
      )!,
      equippedOutfit: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}equipped_outfit'],
      )!,
      lastFedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_fed_at'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      equippedSlotsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}equipped_slots_json'],
      )!,
      pathLevel: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}path_level'],
      )!,
      pathXp: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}path_xp'],
      )!,
    );
  }

  @override
  $RecoveryPetsTable createAlias(String alias) {
    return $RecoveryPetsTable(attachedDatabase, alias);
  }
}

class RecoveryPetRow extends DataClass implements Insertable<RecoveryPetRow> {
  final String id;
  final String name;
  final String speciesOrStyle;
  final double energy;
  final double bond;
  final String mood;
  final int sparks;
  final String unlockedItems;
  final String equippedOutfit;
  final int lastFedAt;
  final int createdAt;
  final String equippedSlotsJson;
  final int pathLevel;
  final int pathXp;
  const RecoveryPetRow({
    required this.id,
    required this.name,
    required this.speciesOrStyle,
    required this.energy,
    required this.bond,
    required this.mood,
    required this.sparks,
    required this.unlockedItems,
    required this.equippedOutfit,
    required this.lastFedAt,
    required this.createdAt,
    required this.equippedSlotsJson,
    required this.pathLevel,
    required this.pathXp,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['species_or_style'] = Variable<String>(speciesOrStyle);
    map['energy'] = Variable<double>(energy);
    map['bond'] = Variable<double>(bond);
    map['mood'] = Variable<String>(mood);
    map['sparks'] = Variable<int>(sparks);
    map['unlocked_items'] = Variable<String>(unlockedItems);
    map['equipped_outfit'] = Variable<String>(equippedOutfit);
    map['last_fed_at'] = Variable<int>(lastFedAt);
    map['created_at'] = Variable<int>(createdAt);
    map['equipped_slots_json'] = Variable<String>(equippedSlotsJson);
    map['path_level'] = Variable<int>(pathLevel);
    map['path_xp'] = Variable<int>(pathXp);
    return map;
  }

  RecoveryPetsCompanion toCompanion(bool nullToAbsent) {
    return RecoveryPetsCompanion(
      id: Value(id),
      name: Value(name),
      speciesOrStyle: Value(speciesOrStyle),
      energy: Value(energy),
      bond: Value(bond),
      mood: Value(mood),
      sparks: Value(sparks),
      unlockedItems: Value(unlockedItems),
      equippedOutfit: Value(equippedOutfit),
      lastFedAt: Value(lastFedAt),
      createdAt: Value(createdAt),
      equippedSlotsJson: Value(equippedSlotsJson),
      pathLevel: Value(pathLevel),
      pathXp: Value(pathXp),
    );
  }

  factory RecoveryPetRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RecoveryPetRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      speciesOrStyle: serializer.fromJson<String>(json['speciesOrStyle']),
      energy: serializer.fromJson<double>(json['energy']),
      bond: serializer.fromJson<double>(json['bond']),
      mood: serializer.fromJson<String>(json['mood']),
      sparks: serializer.fromJson<int>(json['sparks']),
      unlockedItems: serializer.fromJson<String>(json['unlockedItems']),
      equippedOutfit: serializer.fromJson<String>(json['equippedOutfit']),
      lastFedAt: serializer.fromJson<int>(json['lastFedAt']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      equippedSlotsJson: serializer.fromJson<String>(json['equippedSlotsJson']),
      pathLevel: serializer.fromJson<int>(json['pathLevel']),
      pathXp: serializer.fromJson<int>(json['pathXp']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'speciesOrStyle': serializer.toJson<String>(speciesOrStyle),
      'energy': serializer.toJson<double>(energy),
      'bond': serializer.toJson<double>(bond),
      'mood': serializer.toJson<String>(mood),
      'sparks': serializer.toJson<int>(sparks),
      'unlockedItems': serializer.toJson<String>(unlockedItems),
      'equippedOutfit': serializer.toJson<String>(equippedOutfit),
      'lastFedAt': serializer.toJson<int>(lastFedAt),
      'createdAt': serializer.toJson<int>(createdAt),
      'equippedSlotsJson': serializer.toJson<String>(equippedSlotsJson),
      'pathLevel': serializer.toJson<int>(pathLevel),
      'pathXp': serializer.toJson<int>(pathXp),
    };
  }

  RecoveryPetRow copyWith({
    String? id,
    String? name,
    String? speciesOrStyle,
    double? energy,
    double? bond,
    String? mood,
    int? sparks,
    String? unlockedItems,
    String? equippedOutfit,
    int? lastFedAt,
    int? createdAt,
    String? equippedSlotsJson,
    int? pathLevel,
    int? pathXp,
  }) => RecoveryPetRow(
    id: id ?? this.id,
    name: name ?? this.name,
    speciesOrStyle: speciesOrStyle ?? this.speciesOrStyle,
    energy: energy ?? this.energy,
    bond: bond ?? this.bond,
    mood: mood ?? this.mood,
    sparks: sparks ?? this.sparks,
    unlockedItems: unlockedItems ?? this.unlockedItems,
    equippedOutfit: equippedOutfit ?? this.equippedOutfit,
    lastFedAt: lastFedAt ?? this.lastFedAt,
    createdAt: createdAt ?? this.createdAt,
    equippedSlotsJson: equippedSlotsJson ?? this.equippedSlotsJson,
    pathLevel: pathLevel ?? this.pathLevel,
    pathXp: pathXp ?? this.pathXp,
  );
  RecoveryPetRow copyWithCompanion(RecoveryPetsCompanion data) {
    return RecoveryPetRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      speciesOrStyle: data.speciesOrStyle.present
          ? data.speciesOrStyle.value
          : this.speciesOrStyle,
      energy: data.energy.present ? data.energy.value : this.energy,
      bond: data.bond.present ? data.bond.value : this.bond,
      mood: data.mood.present ? data.mood.value : this.mood,
      sparks: data.sparks.present ? data.sparks.value : this.sparks,
      unlockedItems: data.unlockedItems.present
          ? data.unlockedItems.value
          : this.unlockedItems,
      equippedOutfit: data.equippedOutfit.present
          ? data.equippedOutfit.value
          : this.equippedOutfit,
      lastFedAt: data.lastFedAt.present ? data.lastFedAt.value : this.lastFedAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      equippedSlotsJson: data.equippedSlotsJson.present
          ? data.equippedSlotsJson.value
          : this.equippedSlotsJson,
      pathLevel: data.pathLevel.present ? data.pathLevel.value : this.pathLevel,
      pathXp: data.pathXp.present ? data.pathXp.value : this.pathXp,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RecoveryPetRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('speciesOrStyle: $speciesOrStyle, ')
          ..write('energy: $energy, ')
          ..write('bond: $bond, ')
          ..write('mood: $mood, ')
          ..write('sparks: $sparks, ')
          ..write('unlockedItems: $unlockedItems, ')
          ..write('equippedOutfit: $equippedOutfit, ')
          ..write('lastFedAt: $lastFedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('equippedSlotsJson: $equippedSlotsJson, ')
          ..write('pathLevel: $pathLevel, ')
          ..write('pathXp: $pathXp')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    speciesOrStyle,
    energy,
    bond,
    mood,
    sparks,
    unlockedItems,
    equippedOutfit,
    lastFedAt,
    createdAt,
    equippedSlotsJson,
    pathLevel,
    pathXp,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RecoveryPetRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.speciesOrStyle == this.speciesOrStyle &&
          other.energy == this.energy &&
          other.bond == this.bond &&
          other.mood == this.mood &&
          other.sparks == this.sparks &&
          other.unlockedItems == this.unlockedItems &&
          other.equippedOutfit == this.equippedOutfit &&
          other.lastFedAt == this.lastFedAt &&
          other.createdAt == this.createdAt &&
          other.equippedSlotsJson == this.equippedSlotsJson &&
          other.pathLevel == this.pathLevel &&
          other.pathXp == this.pathXp);
}

class RecoveryPetsCompanion extends UpdateCompanion<RecoveryPetRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> speciesOrStyle;
  final Value<double> energy;
  final Value<double> bond;
  final Value<String> mood;
  final Value<int> sparks;
  final Value<String> unlockedItems;
  final Value<String> equippedOutfit;
  final Value<int> lastFedAt;
  final Value<int> createdAt;
  final Value<String> equippedSlotsJson;
  final Value<int> pathLevel;
  final Value<int> pathXp;
  final Value<int> rowid;
  const RecoveryPetsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.speciesOrStyle = const Value.absent(),
    this.energy = const Value.absent(),
    this.bond = const Value.absent(),
    this.mood = const Value.absent(),
    this.sparks = const Value.absent(),
    this.unlockedItems = const Value.absent(),
    this.equippedOutfit = const Value.absent(),
    this.lastFedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.equippedSlotsJson = const Value.absent(),
    this.pathLevel = const Value.absent(),
    this.pathXp = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RecoveryPetsCompanion.insert({
    required String id,
    required String name,
    this.speciesOrStyle = const Value.absent(),
    this.energy = const Value.absent(),
    this.bond = const Value.absent(),
    this.mood = const Value.absent(),
    this.sparks = const Value.absent(),
    this.unlockedItems = const Value.absent(),
    this.equippedOutfit = const Value.absent(),
    required int lastFedAt,
    required int createdAt,
    this.equippedSlotsJson = const Value.absent(),
    this.pathLevel = const Value.absent(),
    this.pathXp = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       lastFedAt = Value(lastFedAt),
       createdAt = Value(createdAt);
  static Insertable<RecoveryPetRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? speciesOrStyle,
    Expression<double>? energy,
    Expression<double>? bond,
    Expression<String>? mood,
    Expression<int>? sparks,
    Expression<String>? unlockedItems,
    Expression<String>? equippedOutfit,
    Expression<int>? lastFedAt,
    Expression<int>? createdAt,
    Expression<String>? equippedSlotsJson,
    Expression<int>? pathLevel,
    Expression<int>? pathXp,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (speciesOrStyle != null) 'species_or_style': speciesOrStyle,
      if (energy != null) 'energy': energy,
      if (bond != null) 'bond': bond,
      if (mood != null) 'mood': mood,
      if (sparks != null) 'sparks': sparks,
      if (unlockedItems != null) 'unlocked_items': unlockedItems,
      if (equippedOutfit != null) 'equipped_outfit': equippedOutfit,
      if (lastFedAt != null) 'last_fed_at': lastFedAt,
      if (createdAt != null) 'created_at': createdAt,
      if (equippedSlotsJson != null) 'equipped_slots_json': equippedSlotsJson,
      if (pathLevel != null) 'path_level': pathLevel,
      if (pathXp != null) 'path_xp': pathXp,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RecoveryPetsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? speciesOrStyle,
    Value<double>? energy,
    Value<double>? bond,
    Value<String>? mood,
    Value<int>? sparks,
    Value<String>? unlockedItems,
    Value<String>? equippedOutfit,
    Value<int>? lastFedAt,
    Value<int>? createdAt,
    Value<String>? equippedSlotsJson,
    Value<int>? pathLevel,
    Value<int>? pathXp,
    Value<int>? rowid,
  }) {
    return RecoveryPetsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      speciesOrStyle: speciesOrStyle ?? this.speciesOrStyle,
      energy: energy ?? this.energy,
      bond: bond ?? this.bond,
      mood: mood ?? this.mood,
      sparks: sparks ?? this.sparks,
      unlockedItems: unlockedItems ?? this.unlockedItems,
      equippedOutfit: equippedOutfit ?? this.equippedOutfit,
      lastFedAt: lastFedAt ?? this.lastFedAt,
      createdAt: createdAt ?? this.createdAt,
      equippedSlotsJson: equippedSlotsJson ?? this.equippedSlotsJson,
      pathLevel: pathLevel ?? this.pathLevel,
      pathXp: pathXp ?? this.pathXp,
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
    if (speciesOrStyle.present) {
      map['species_or_style'] = Variable<String>(speciesOrStyle.value);
    }
    if (energy.present) {
      map['energy'] = Variable<double>(energy.value);
    }
    if (bond.present) {
      map['bond'] = Variable<double>(bond.value);
    }
    if (mood.present) {
      map['mood'] = Variable<String>(mood.value);
    }
    if (sparks.present) {
      map['sparks'] = Variable<int>(sparks.value);
    }
    if (unlockedItems.present) {
      map['unlocked_items'] = Variable<String>(unlockedItems.value);
    }
    if (equippedOutfit.present) {
      map['equipped_outfit'] = Variable<String>(equippedOutfit.value);
    }
    if (lastFedAt.present) {
      map['last_fed_at'] = Variable<int>(lastFedAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (equippedSlotsJson.present) {
      map['equipped_slots_json'] = Variable<String>(equippedSlotsJson.value);
    }
    if (pathLevel.present) {
      map['path_level'] = Variable<int>(pathLevel.value);
    }
    if (pathXp.present) {
      map['path_xp'] = Variable<int>(pathXp.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RecoveryPetsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('speciesOrStyle: $speciesOrStyle, ')
          ..write('energy: $energy, ')
          ..write('bond: $bond, ')
          ..write('mood: $mood, ')
          ..write('sparks: $sparks, ')
          ..write('unlockedItems: $unlockedItems, ')
          ..write('equippedOutfit: $equippedOutfit, ')
          ..write('lastFedAt: $lastFedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('equippedSlotsJson: $equippedSlotsJson, ')
          ..write('pathLevel: $pathLevel, ')
          ..write('pathXp: $pathXp, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PetEventsTable extends PetEvents
    with TableInfo<$PetEventsTable, PetEventRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PetEventsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _petIdMeta = const VerificationMeta('petId');
  @override
  late final GeneratedColumn<String> petId = GeneratedColumn<String>(
    'pet_id',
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
  static const VerificationMeta _sparksDeltaMeta = const VerificationMeta(
    'sparksDelta',
  );
  @override
  late final GeneratedColumn<int> sparksDelta = GeneratedColumn<int>(
    'sparks_delta',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _timestampMeta = const VerificationMeta(
    'timestamp',
  );
  @override
  late final GeneratedColumn<int> timestamp = GeneratedColumn<int>(
    'timestamp',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _metaJsonMeta = const VerificationMeta(
    'metaJson',
  );
  @override
  late final GeneratedColumn<String> metaJson = GeneratedColumn<String>(
    'meta_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    petId,
    eventType,
    sparksDelta,
    timestamp,
    metaJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pet_events';
  @override
  VerificationContext validateIntegrity(
    Insertable<PetEventRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('pet_id')) {
      context.handle(
        _petIdMeta,
        petId.isAcceptableOrUnknown(data['pet_id']!, _petIdMeta),
      );
    } else if (isInserting) {
      context.missing(_petIdMeta);
    }
    if (data.containsKey('event_type')) {
      context.handle(
        _eventTypeMeta,
        eventType.isAcceptableOrUnknown(data['event_type']!, _eventTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_eventTypeMeta);
    }
    if (data.containsKey('sparks_delta')) {
      context.handle(
        _sparksDeltaMeta,
        sparksDelta.isAcceptableOrUnknown(
          data['sparks_delta']!,
          _sparksDeltaMeta,
        ),
      );
    }
    if (data.containsKey('timestamp')) {
      context.handle(
        _timestampMeta,
        timestamp.isAcceptableOrUnknown(data['timestamp']!, _timestampMeta),
      );
    } else if (isInserting) {
      context.missing(_timestampMeta);
    }
    if (data.containsKey('meta_json')) {
      context.handle(
        _metaJsonMeta,
        metaJson.isAcceptableOrUnknown(data['meta_json']!, _metaJsonMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PetEventRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PetEventRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      petId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pet_id'],
      )!,
      eventType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}event_type'],
      )!,
      sparksDelta: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sparks_delta'],
      )!,
      timestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}timestamp'],
      )!,
      metaJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}meta_json'],
      ),
    );
  }

  @override
  $PetEventsTable createAlias(String alias) {
    return $PetEventsTable(attachedDatabase, alias);
  }
}

class PetEventRow extends DataClass implements Insertable<PetEventRow> {
  final String id;
  final String petId;
  final String eventType;
  final int sparksDelta;
  final int timestamp;
  final String? metaJson;
  const PetEventRow({
    required this.id,
    required this.petId,
    required this.eventType,
    required this.sparksDelta,
    required this.timestamp,
    this.metaJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['pet_id'] = Variable<String>(petId);
    map['event_type'] = Variable<String>(eventType);
    map['sparks_delta'] = Variable<int>(sparksDelta);
    map['timestamp'] = Variable<int>(timestamp);
    if (!nullToAbsent || metaJson != null) {
      map['meta_json'] = Variable<String>(metaJson);
    }
    return map;
  }

  PetEventsCompanion toCompanion(bool nullToAbsent) {
    return PetEventsCompanion(
      id: Value(id),
      petId: Value(petId),
      eventType: Value(eventType),
      sparksDelta: Value(sparksDelta),
      timestamp: Value(timestamp),
      metaJson: metaJson == null && nullToAbsent
          ? const Value.absent()
          : Value(metaJson),
    );
  }

  factory PetEventRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PetEventRow(
      id: serializer.fromJson<String>(json['id']),
      petId: serializer.fromJson<String>(json['petId']),
      eventType: serializer.fromJson<String>(json['eventType']),
      sparksDelta: serializer.fromJson<int>(json['sparksDelta']),
      timestamp: serializer.fromJson<int>(json['timestamp']),
      metaJson: serializer.fromJson<String?>(json['metaJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'petId': serializer.toJson<String>(petId),
      'eventType': serializer.toJson<String>(eventType),
      'sparksDelta': serializer.toJson<int>(sparksDelta),
      'timestamp': serializer.toJson<int>(timestamp),
      'metaJson': serializer.toJson<String?>(metaJson),
    };
  }

  PetEventRow copyWith({
    String? id,
    String? petId,
    String? eventType,
    int? sparksDelta,
    int? timestamp,
    Value<String?> metaJson = const Value.absent(),
  }) => PetEventRow(
    id: id ?? this.id,
    petId: petId ?? this.petId,
    eventType: eventType ?? this.eventType,
    sparksDelta: sparksDelta ?? this.sparksDelta,
    timestamp: timestamp ?? this.timestamp,
    metaJson: metaJson.present ? metaJson.value : this.metaJson,
  );
  PetEventRow copyWithCompanion(PetEventsCompanion data) {
    return PetEventRow(
      id: data.id.present ? data.id.value : this.id,
      petId: data.petId.present ? data.petId.value : this.petId,
      eventType: data.eventType.present ? data.eventType.value : this.eventType,
      sparksDelta: data.sparksDelta.present
          ? data.sparksDelta.value
          : this.sparksDelta,
      timestamp: data.timestamp.present ? data.timestamp.value : this.timestamp,
      metaJson: data.metaJson.present ? data.metaJson.value : this.metaJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PetEventRow(')
          ..write('id: $id, ')
          ..write('petId: $petId, ')
          ..write('eventType: $eventType, ')
          ..write('sparksDelta: $sparksDelta, ')
          ..write('timestamp: $timestamp, ')
          ..write('metaJson: $metaJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, petId, eventType, sparksDelta, timestamp, metaJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PetEventRow &&
          other.id == this.id &&
          other.petId == this.petId &&
          other.eventType == this.eventType &&
          other.sparksDelta == this.sparksDelta &&
          other.timestamp == this.timestamp &&
          other.metaJson == this.metaJson);
}

class PetEventsCompanion extends UpdateCompanion<PetEventRow> {
  final Value<String> id;
  final Value<String> petId;
  final Value<String> eventType;
  final Value<int> sparksDelta;
  final Value<int> timestamp;
  final Value<String?> metaJson;
  final Value<int> rowid;
  const PetEventsCompanion({
    this.id = const Value.absent(),
    this.petId = const Value.absent(),
    this.eventType = const Value.absent(),
    this.sparksDelta = const Value.absent(),
    this.timestamp = const Value.absent(),
    this.metaJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PetEventsCompanion.insert({
    required String id,
    required String petId,
    required String eventType,
    this.sparksDelta = const Value.absent(),
    required int timestamp,
    this.metaJson = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       petId = Value(petId),
       eventType = Value(eventType),
       timestamp = Value(timestamp);
  static Insertable<PetEventRow> custom({
    Expression<String>? id,
    Expression<String>? petId,
    Expression<String>? eventType,
    Expression<int>? sparksDelta,
    Expression<int>? timestamp,
    Expression<String>? metaJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (petId != null) 'pet_id': petId,
      if (eventType != null) 'event_type': eventType,
      if (sparksDelta != null) 'sparks_delta': sparksDelta,
      if (timestamp != null) 'timestamp': timestamp,
      if (metaJson != null) 'meta_json': metaJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PetEventsCompanion copyWith({
    Value<String>? id,
    Value<String>? petId,
    Value<String>? eventType,
    Value<int>? sparksDelta,
    Value<int>? timestamp,
    Value<String?>? metaJson,
    Value<int>? rowid,
  }) {
    return PetEventsCompanion(
      id: id ?? this.id,
      petId: petId ?? this.petId,
      eventType: eventType ?? this.eventType,
      sparksDelta: sparksDelta ?? this.sparksDelta,
      timestamp: timestamp ?? this.timestamp,
      metaJson: metaJson ?? this.metaJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (petId.present) {
      map['pet_id'] = Variable<String>(petId.value);
    }
    if (eventType.present) {
      map['event_type'] = Variable<String>(eventType.value);
    }
    if (sparksDelta.present) {
      map['sparks_delta'] = Variable<int>(sparksDelta.value);
    }
    if (timestamp.present) {
      map['timestamp'] = Variable<int>(timestamp.value);
    }
    if (metaJson.present) {
      map['meta_json'] = Variable<String>(metaJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PetEventsCompanion(')
          ..write('id: $id, ')
          ..write('petId: $petId, ')
          ..write('eventType: $eventType, ')
          ..write('sparksDelta: $sparksDelta, ')
          ..write('timestamp: $timestamp, ')
          ..write('metaJson: $metaJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FeedPostsTable extends FeedPosts
    with TableInfo<$FeedPostsTable, FeedPost> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FeedPostsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _authorAliasMeta = const VerificationMeta(
    'authorAlias',
  );
  @override
  late final GeneratedColumn<String> authorAlias = GeneratedColumn<String>(
    'author_alias',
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
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 1,
      maxTextLength: 480,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _shapeJsonMeta = const VerificationMeta(
    'shapeJson',
  );
  @override
  late final GeneratedColumn<String> shapeJson = GeneratedColumn<String>(
    'shape_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _needsSupportMeta = const VerificationMeta(
    'needsSupport',
  );
  @override
  late final GeneratedColumn<bool> needsSupport = GeneratedColumn<bool>(
    'needs_support',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("needs_support" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('visible'),
  );
  static const VerificationMeta _flagCountMeta = const VerificationMeta(
    'flagCount',
  );
  @override
  late final GeneratedColumn<int> flagCount = GeneratedColumn<int>(
    'flag_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _strengthCountMeta = const VerificationMeta(
    'strengthCount',
  );
  @override
  late final GeneratedColumn<int> strengthCount = GeneratedColumn<int>(
    'strength_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _proudCountMeta = const VerificationMeta(
    'proudCount',
  );
  @override
  late final GeneratedColumn<int> proudCount = GeneratedColumn<int>(
    'proud_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _respectCountMeta = const VerificationMeta(
    'respectCount',
  );
  @override
  late final GeneratedColumn<int> respectCount = GeneratedColumn<int>(
    'respect_count',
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
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isMineMeta = const VerificationMeta('isMine');
  @override
  late final GeneratedColumn<bool> isMine = GeneratedColumn<bool>(
    'is_mine',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_mine" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    authorAlias,
    kind,
    body,
    shapeJson,
    needsSupport,
    status,
    flagCount,
    strengthCount,
    proudCount,
    respectCount,
    createdAt,
    isMine,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'feed_posts';
  @override
  VerificationContext validateIntegrity(
    Insertable<FeedPost> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('author_alias')) {
      context.handle(
        _authorAliasMeta,
        authorAlias.isAcceptableOrUnknown(
          data['author_alias']!,
          _authorAliasMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_authorAliasMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('body')) {
      context.handle(
        _bodyMeta,
        body.isAcceptableOrUnknown(data['body']!, _bodyMeta),
      );
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    if (data.containsKey('shape_json')) {
      context.handle(
        _shapeJsonMeta,
        shapeJson.isAcceptableOrUnknown(data['shape_json']!, _shapeJsonMeta),
      );
    }
    if (data.containsKey('needs_support')) {
      context.handle(
        _needsSupportMeta,
        needsSupport.isAcceptableOrUnknown(
          data['needs_support']!,
          _needsSupportMeta,
        ),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('flag_count')) {
      context.handle(
        _flagCountMeta,
        flagCount.isAcceptableOrUnknown(data['flag_count']!, _flagCountMeta),
      );
    }
    if (data.containsKey('strength_count')) {
      context.handle(
        _strengthCountMeta,
        strengthCount.isAcceptableOrUnknown(
          data['strength_count']!,
          _strengthCountMeta,
        ),
      );
    }
    if (data.containsKey('proud_count')) {
      context.handle(
        _proudCountMeta,
        proudCount.isAcceptableOrUnknown(data['proud_count']!, _proudCountMeta),
      );
    }
    if (data.containsKey('respect_count')) {
      context.handle(
        _respectCountMeta,
        respectCount.isAcceptableOrUnknown(
          data['respect_count']!,
          _respectCountMeta,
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
    if (data.containsKey('is_mine')) {
      context.handle(
        _isMineMeta,
        isMine.isAcceptableOrUnknown(data['is_mine']!, _isMineMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  FeedPost map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FeedPost(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      authorAlias: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}author_alias'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      body: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body'],
      )!,
      shapeJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}shape_json'],
      ),
      needsSupport: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}needs_support'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      flagCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}flag_count'],
      )!,
      strengthCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}strength_count'],
      )!,
      proudCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}proud_count'],
      )!,
      respectCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}respect_count'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      isMine: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_mine'],
      )!,
    );
  }

  @override
  $FeedPostsTable createAlias(String alias) {
    return $FeedPostsTable(attachedDatabase, alias);
  }
}

class FeedPost extends DataClass implements Insertable<FeedPost> {
  final String id;
  final String authorAlias;

  /// story | chip | shape
  final String kind;
  final String body;

  /// Optional constellation share payload (relative star positions).
  final String? shapeJson;

  /// true when relapse-language was detected — post publishes but renders a
  /// persistent support-resources footer (rule C4).
  final bool needsSupport;

  /// visible | pending | hidden
  final String status;
  final int flagCount;

  /// Masked support reaction counts (Volume III support_reactions).
  final int strengthCount;
  final int proudCount;
  final int respectCount;
  final int createdAt;
  final bool isMine;
  const FeedPost({
    required this.id,
    required this.authorAlias,
    required this.kind,
    required this.body,
    this.shapeJson,
    required this.needsSupport,
    required this.status,
    required this.flagCount,
    required this.strengthCount,
    required this.proudCount,
    required this.respectCount,
    required this.createdAt,
    required this.isMine,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['author_alias'] = Variable<String>(authorAlias);
    map['kind'] = Variable<String>(kind);
    map['body'] = Variable<String>(body);
    if (!nullToAbsent || shapeJson != null) {
      map['shape_json'] = Variable<String>(shapeJson);
    }
    map['needs_support'] = Variable<bool>(needsSupport);
    map['status'] = Variable<String>(status);
    map['flag_count'] = Variable<int>(flagCount);
    map['strength_count'] = Variable<int>(strengthCount);
    map['proud_count'] = Variable<int>(proudCount);
    map['respect_count'] = Variable<int>(respectCount);
    map['created_at'] = Variable<int>(createdAt);
    map['is_mine'] = Variable<bool>(isMine);
    return map;
  }

  FeedPostsCompanion toCompanion(bool nullToAbsent) {
    return FeedPostsCompanion(
      id: Value(id),
      authorAlias: Value(authorAlias),
      kind: Value(kind),
      body: Value(body),
      shapeJson: shapeJson == null && nullToAbsent
          ? const Value.absent()
          : Value(shapeJson),
      needsSupport: Value(needsSupport),
      status: Value(status),
      flagCount: Value(flagCount),
      strengthCount: Value(strengthCount),
      proudCount: Value(proudCount),
      respectCount: Value(respectCount),
      createdAt: Value(createdAt),
      isMine: Value(isMine),
    );
  }

  factory FeedPost.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FeedPost(
      id: serializer.fromJson<String>(json['id']),
      authorAlias: serializer.fromJson<String>(json['authorAlias']),
      kind: serializer.fromJson<String>(json['kind']),
      body: serializer.fromJson<String>(json['body']),
      shapeJson: serializer.fromJson<String?>(json['shapeJson']),
      needsSupport: serializer.fromJson<bool>(json['needsSupport']),
      status: serializer.fromJson<String>(json['status']),
      flagCount: serializer.fromJson<int>(json['flagCount']),
      strengthCount: serializer.fromJson<int>(json['strengthCount']),
      proudCount: serializer.fromJson<int>(json['proudCount']),
      respectCount: serializer.fromJson<int>(json['respectCount']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      isMine: serializer.fromJson<bool>(json['isMine']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'authorAlias': serializer.toJson<String>(authorAlias),
      'kind': serializer.toJson<String>(kind),
      'body': serializer.toJson<String>(body),
      'shapeJson': serializer.toJson<String?>(shapeJson),
      'needsSupport': serializer.toJson<bool>(needsSupport),
      'status': serializer.toJson<String>(status),
      'flagCount': serializer.toJson<int>(flagCount),
      'strengthCount': serializer.toJson<int>(strengthCount),
      'proudCount': serializer.toJson<int>(proudCount),
      'respectCount': serializer.toJson<int>(respectCount),
      'createdAt': serializer.toJson<int>(createdAt),
      'isMine': serializer.toJson<bool>(isMine),
    };
  }

  FeedPost copyWith({
    String? id,
    String? authorAlias,
    String? kind,
    String? body,
    Value<String?> shapeJson = const Value.absent(),
    bool? needsSupport,
    String? status,
    int? flagCount,
    int? strengthCount,
    int? proudCount,
    int? respectCount,
    int? createdAt,
    bool? isMine,
  }) => FeedPost(
    id: id ?? this.id,
    authorAlias: authorAlias ?? this.authorAlias,
    kind: kind ?? this.kind,
    body: body ?? this.body,
    shapeJson: shapeJson.present ? shapeJson.value : this.shapeJson,
    needsSupport: needsSupport ?? this.needsSupport,
    status: status ?? this.status,
    flagCount: flagCount ?? this.flagCount,
    strengthCount: strengthCount ?? this.strengthCount,
    proudCount: proudCount ?? this.proudCount,
    respectCount: respectCount ?? this.respectCount,
    createdAt: createdAt ?? this.createdAt,
    isMine: isMine ?? this.isMine,
  );
  FeedPost copyWithCompanion(FeedPostsCompanion data) {
    return FeedPost(
      id: data.id.present ? data.id.value : this.id,
      authorAlias: data.authorAlias.present
          ? data.authorAlias.value
          : this.authorAlias,
      kind: data.kind.present ? data.kind.value : this.kind,
      body: data.body.present ? data.body.value : this.body,
      shapeJson: data.shapeJson.present ? data.shapeJson.value : this.shapeJson,
      needsSupport: data.needsSupport.present
          ? data.needsSupport.value
          : this.needsSupport,
      status: data.status.present ? data.status.value : this.status,
      flagCount: data.flagCount.present ? data.flagCount.value : this.flagCount,
      strengthCount: data.strengthCount.present
          ? data.strengthCount.value
          : this.strengthCount,
      proudCount: data.proudCount.present
          ? data.proudCount.value
          : this.proudCount,
      respectCount: data.respectCount.present
          ? data.respectCount.value
          : this.respectCount,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      isMine: data.isMine.present ? data.isMine.value : this.isMine,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FeedPost(')
          ..write('id: $id, ')
          ..write('authorAlias: $authorAlias, ')
          ..write('kind: $kind, ')
          ..write('body: $body, ')
          ..write('shapeJson: $shapeJson, ')
          ..write('needsSupport: $needsSupport, ')
          ..write('status: $status, ')
          ..write('flagCount: $flagCount, ')
          ..write('strengthCount: $strengthCount, ')
          ..write('proudCount: $proudCount, ')
          ..write('respectCount: $respectCount, ')
          ..write('createdAt: $createdAt, ')
          ..write('isMine: $isMine')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    authorAlias,
    kind,
    body,
    shapeJson,
    needsSupport,
    status,
    flagCount,
    strengthCount,
    proudCount,
    respectCount,
    createdAt,
    isMine,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FeedPost &&
          other.id == this.id &&
          other.authorAlias == this.authorAlias &&
          other.kind == this.kind &&
          other.body == this.body &&
          other.shapeJson == this.shapeJson &&
          other.needsSupport == this.needsSupport &&
          other.status == this.status &&
          other.flagCount == this.flagCount &&
          other.strengthCount == this.strengthCount &&
          other.proudCount == this.proudCount &&
          other.respectCount == this.respectCount &&
          other.createdAt == this.createdAt &&
          other.isMine == this.isMine);
}

class FeedPostsCompanion extends UpdateCompanion<FeedPost> {
  final Value<String> id;
  final Value<String> authorAlias;
  final Value<String> kind;
  final Value<String> body;
  final Value<String?> shapeJson;
  final Value<bool> needsSupport;
  final Value<String> status;
  final Value<int> flagCount;
  final Value<int> strengthCount;
  final Value<int> proudCount;
  final Value<int> respectCount;
  final Value<int> createdAt;
  final Value<bool> isMine;
  final Value<int> rowid;
  const FeedPostsCompanion({
    this.id = const Value.absent(),
    this.authorAlias = const Value.absent(),
    this.kind = const Value.absent(),
    this.body = const Value.absent(),
    this.shapeJson = const Value.absent(),
    this.needsSupport = const Value.absent(),
    this.status = const Value.absent(),
    this.flagCount = const Value.absent(),
    this.strengthCount = const Value.absent(),
    this.proudCount = const Value.absent(),
    this.respectCount = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.isMine = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FeedPostsCompanion.insert({
    required String id,
    required String authorAlias,
    required String kind,
    required String body,
    this.shapeJson = const Value.absent(),
    this.needsSupport = const Value.absent(),
    this.status = const Value.absent(),
    this.flagCount = const Value.absent(),
    this.strengthCount = const Value.absent(),
    this.proudCount = const Value.absent(),
    this.respectCount = const Value.absent(),
    required int createdAt,
    this.isMine = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       authorAlias = Value(authorAlias),
       kind = Value(kind),
       body = Value(body),
       createdAt = Value(createdAt);
  static Insertable<FeedPost> custom({
    Expression<String>? id,
    Expression<String>? authorAlias,
    Expression<String>? kind,
    Expression<String>? body,
    Expression<String>? shapeJson,
    Expression<bool>? needsSupport,
    Expression<String>? status,
    Expression<int>? flagCount,
    Expression<int>? strengthCount,
    Expression<int>? proudCount,
    Expression<int>? respectCount,
    Expression<int>? createdAt,
    Expression<bool>? isMine,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (authorAlias != null) 'author_alias': authorAlias,
      if (kind != null) 'kind': kind,
      if (body != null) 'body': body,
      if (shapeJson != null) 'shape_json': shapeJson,
      if (needsSupport != null) 'needs_support': needsSupport,
      if (status != null) 'status': status,
      if (flagCount != null) 'flag_count': flagCount,
      if (strengthCount != null) 'strength_count': strengthCount,
      if (proudCount != null) 'proud_count': proudCount,
      if (respectCount != null) 'respect_count': respectCount,
      if (createdAt != null) 'created_at': createdAt,
      if (isMine != null) 'is_mine': isMine,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FeedPostsCompanion copyWith({
    Value<String>? id,
    Value<String>? authorAlias,
    Value<String>? kind,
    Value<String>? body,
    Value<String?>? shapeJson,
    Value<bool>? needsSupport,
    Value<String>? status,
    Value<int>? flagCount,
    Value<int>? strengthCount,
    Value<int>? proudCount,
    Value<int>? respectCount,
    Value<int>? createdAt,
    Value<bool>? isMine,
    Value<int>? rowid,
  }) {
    return FeedPostsCompanion(
      id: id ?? this.id,
      authorAlias: authorAlias ?? this.authorAlias,
      kind: kind ?? this.kind,
      body: body ?? this.body,
      shapeJson: shapeJson ?? this.shapeJson,
      needsSupport: needsSupport ?? this.needsSupport,
      status: status ?? this.status,
      flagCount: flagCount ?? this.flagCount,
      strengthCount: strengthCount ?? this.strengthCount,
      proudCount: proudCount ?? this.proudCount,
      respectCount: respectCount ?? this.respectCount,
      createdAt: createdAt ?? this.createdAt,
      isMine: isMine ?? this.isMine,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (authorAlias.present) {
      map['author_alias'] = Variable<String>(authorAlias.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (shapeJson.present) {
      map['shape_json'] = Variable<String>(shapeJson.value);
    }
    if (needsSupport.present) {
      map['needs_support'] = Variable<bool>(needsSupport.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (flagCount.present) {
      map['flag_count'] = Variable<int>(flagCount.value);
    }
    if (strengthCount.present) {
      map['strength_count'] = Variable<int>(strengthCount.value);
    }
    if (proudCount.present) {
      map['proud_count'] = Variable<int>(proudCount.value);
    }
    if (respectCount.present) {
      map['respect_count'] = Variable<int>(respectCount.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (isMine.present) {
      map['is_mine'] = Variable<bool>(isMine.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FeedPostsCompanion(')
          ..write('id: $id, ')
          ..write('authorAlias: $authorAlias, ')
          ..write('kind: $kind, ')
          ..write('body: $body, ')
          ..write('shapeJson: $shapeJson, ')
          ..write('needsSupport: $needsSupport, ')
          ..write('status: $status, ')
          ..write('flagCount: $flagCount, ')
          ..write('strengthCount: $strengthCount, ')
          ..write('proudCount: $proudCount, ')
          ..write('respectCount: $respectCount, ')
          ..write('createdAt: $createdAt, ')
          ..write('isMine: $isMine, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FellowshipSyncsTable extends FellowshipSyncs
    with TableInfo<$FellowshipSyncsTable, FellowshipSync> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FellowshipSyncsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _peerAliasMeta = const VerificationMeta(
    'peerAlias',
  );
  @override
  late final GeneratedColumn<String> peerAlias = GeneratedColumn<String>(
    'peer_alias',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _timestampMeta = const VerificationMeta(
    'timestamp',
  );
  @override
  late final GeneratedColumn<int> timestamp = GeneratedColumn<int>(
    'timestamp',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _xpAwardedMeta = const VerificationMeta(
    'xpAwarded',
  );
  @override
  late final GeneratedColumn<int> xpAwarded = GeneratedColumn<int>(
    'xp_awarded',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _peerKeyB64Meta = const VerificationMeta(
    'peerKeyB64',
  );
  @override
  late final GeneratedColumn<String> peerKeyB64 = GeneratedColumn<String>(
    'peer_key_b64',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _attestedMeta = const VerificationMeta(
    'attested',
  );
  @override
  late final GeneratedColumn<int> attested = GeneratedColumn<int>(
    'attested',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _roleMeta = const VerificationMeta('role');
  @override
  late final GeneratedColumn<String> role = GeneratedColumn<String>(
    'role',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    peerAlias,
    timestamp,
    xpAwarded,
    peerKeyB64,
    attested,
    role,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'fellowship_syncs';
  @override
  VerificationContext validateIntegrity(
    Insertable<FellowshipSync> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('peer_alias')) {
      context.handle(
        _peerAliasMeta,
        peerAlias.isAcceptableOrUnknown(data['peer_alias']!, _peerAliasMeta),
      );
    } else if (isInserting) {
      context.missing(_peerAliasMeta);
    }
    if (data.containsKey('timestamp')) {
      context.handle(
        _timestampMeta,
        timestamp.isAcceptableOrUnknown(data['timestamp']!, _timestampMeta),
      );
    } else if (isInserting) {
      context.missing(_timestampMeta);
    }
    if (data.containsKey('xp_awarded')) {
      context.handle(
        _xpAwardedMeta,
        xpAwarded.isAcceptableOrUnknown(data['xp_awarded']!, _xpAwardedMeta),
      );
    } else if (isInserting) {
      context.missing(_xpAwardedMeta);
    }
    if (data.containsKey('peer_key_b64')) {
      context.handle(
        _peerKeyB64Meta,
        peerKeyB64.isAcceptableOrUnknown(
          data['peer_key_b64']!,
          _peerKeyB64Meta,
        ),
      );
    }
    if (data.containsKey('attested')) {
      context.handle(
        _attestedMeta,
        attested.isAcceptableOrUnknown(data['attested']!, _attestedMeta),
      );
    }
    if (data.containsKey('role')) {
      context.handle(
        _roleMeta,
        role.isAcceptableOrUnknown(data['role']!, _roleMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  FellowshipSync map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FellowshipSync(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      peerAlias: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}peer_alias'],
      )!,
      timestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}timestamp'],
      )!,
      xpAwarded: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}xp_awarded'],
      )!,
      peerKeyB64: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}peer_key_b64'],
      ),
      attested: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attested'],
      )!,
      role: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}role'],
      ),
    );
  }

  @override
  $FellowshipSyncsTable createAlias(String alias) {
    return $FellowshipSyncsTable(attachedDatabase, alias);
  }
}

class FellowshipSync extends DataClass implements Insertable<FellowshipSync> {
  final String id;
  final String peerAlias;
  final int timestamp;
  final int xpAwarded;

  /// The peer's Ed25519 PUBLIC key, base64. Nullable because rows written
  /// before the attestation protocol have none.
  ///
  /// This is the field that makes the 24-hour cooldown meaningful. The old
  /// cooldown was keyed on `peerAlias`, which is a string the PEER CHOOSES —
  /// so "BrightOak" became "BrightOak2" defeated the 24-hour limit
  /// completely. A public key cannot be renamed without regenerating the
  /// install's identity, so the limit now applies to who you are, not to what
  /// you typed.
  final String? peerKeyB64;

  /// 1 when BOTH sides signed a nonce pair for this handshake, 0 otherwise.
  ///
  /// Int rather than bool because Drift stores bools as int and a migration
  /// default is clearer as `0`. Read it as `sync.attested == 1`.
  final int attested;

  /// Which side of the exchange this device was on for this row:
  /// 'inviter' | 'invitee'. Null for pre-attestation rows.
  final String? role;
  const FellowshipSync({
    required this.id,
    required this.peerAlias,
    required this.timestamp,
    required this.xpAwarded,
    this.peerKeyB64,
    required this.attested,
    this.role,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['peer_alias'] = Variable<String>(peerAlias);
    map['timestamp'] = Variable<int>(timestamp);
    map['xp_awarded'] = Variable<int>(xpAwarded);
    if (!nullToAbsent || peerKeyB64 != null) {
      map['peer_key_b64'] = Variable<String>(peerKeyB64);
    }
    map['attested'] = Variable<int>(attested);
    if (!nullToAbsent || role != null) {
      map['role'] = Variable<String>(role);
    }
    return map;
  }

  FellowshipSyncsCompanion toCompanion(bool nullToAbsent) {
    return FellowshipSyncsCompanion(
      id: Value(id),
      peerAlias: Value(peerAlias),
      timestamp: Value(timestamp),
      xpAwarded: Value(xpAwarded),
      peerKeyB64: peerKeyB64 == null && nullToAbsent
          ? const Value.absent()
          : Value(peerKeyB64),
      attested: Value(attested),
      role: role == null && nullToAbsent ? const Value.absent() : Value(role),
    );
  }

  factory FellowshipSync.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FellowshipSync(
      id: serializer.fromJson<String>(json['id']),
      peerAlias: serializer.fromJson<String>(json['peerAlias']),
      timestamp: serializer.fromJson<int>(json['timestamp']),
      xpAwarded: serializer.fromJson<int>(json['xpAwarded']),
      peerKeyB64: serializer.fromJson<String?>(json['peerKeyB64']),
      attested: serializer.fromJson<int>(json['attested']),
      role: serializer.fromJson<String?>(json['role']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'peerAlias': serializer.toJson<String>(peerAlias),
      'timestamp': serializer.toJson<int>(timestamp),
      'xpAwarded': serializer.toJson<int>(xpAwarded),
      'peerKeyB64': serializer.toJson<String?>(peerKeyB64),
      'attested': serializer.toJson<int>(attested),
      'role': serializer.toJson<String?>(role),
    };
  }

  FellowshipSync copyWith({
    String? id,
    String? peerAlias,
    int? timestamp,
    int? xpAwarded,
    Value<String?> peerKeyB64 = const Value.absent(),
    int? attested,
    Value<String?> role = const Value.absent(),
  }) => FellowshipSync(
    id: id ?? this.id,
    peerAlias: peerAlias ?? this.peerAlias,
    timestamp: timestamp ?? this.timestamp,
    xpAwarded: xpAwarded ?? this.xpAwarded,
    peerKeyB64: peerKeyB64.present ? peerKeyB64.value : this.peerKeyB64,
    attested: attested ?? this.attested,
    role: role.present ? role.value : this.role,
  );
  FellowshipSync copyWithCompanion(FellowshipSyncsCompanion data) {
    return FellowshipSync(
      id: data.id.present ? data.id.value : this.id,
      peerAlias: data.peerAlias.present ? data.peerAlias.value : this.peerAlias,
      timestamp: data.timestamp.present ? data.timestamp.value : this.timestamp,
      xpAwarded: data.xpAwarded.present ? data.xpAwarded.value : this.xpAwarded,
      peerKeyB64: data.peerKeyB64.present
          ? data.peerKeyB64.value
          : this.peerKeyB64,
      attested: data.attested.present ? data.attested.value : this.attested,
      role: data.role.present ? data.role.value : this.role,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FellowshipSync(')
          ..write('id: $id, ')
          ..write('peerAlias: $peerAlias, ')
          ..write('timestamp: $timestamp, ')
          ..write('xpAwarded: $xpAwarded, ')
          ..write('peerKeyB64: $peerKeyB64, ')
          ..write('attested: $attested, ')
          ..write('role: $role')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    peerAlias,
    timestamp,
    xpAwarded,
    peerKeyB64,
    attested,
    role,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FellowshipSync &&
          other.id == this.id &&
          other.peerAlias == this.peerAlias &&
          other.timestamp == this.timestamp &&
          other.xpAwarded == this.xpAwarded &&
          other.peerKeyB64 == this.peerKeyB64 &&
          other.attested == this.attested &&
          other.role == this.role);
}

class FellowshipSyncsCompanion extends UpdateCompanion<FellowshipSync> {
  final Value<String> id;
  final Value<String> peerAlias;
  final Value<int> timestamp;
  final Value<int> xpAwarded;
  final Value<String?> peerKeyB64;
  final Value<int> attested;
  final Value<String?> role;
  final Value<int> rowid;
  const FellowshipSyncsCompanion({
    this.id = const Value.absent(),
    this.peerAlias = const Value.absent(),
    this.timestamp = const Value.absent(),
    this.xpAwarded = const Value.absent(),
    this.peerKeyB64 = const Value.absent(),
    this.attested = const Value.absent(),
    this.role = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FellowshipSyncsCompanion.insert({
    required String id,
    required String peerAlias,
    required int timestamp,
    required int xpAwarded,
    this.peerKeyB64 = const Value.absent(),
    this.attested = const Value.absent(),
    this.role = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       peerAlias = Value(peerAlias),
       timestamp = Value(timestamp),
       xpAwarded = Value(xpAwarded);
  static Insertable<FellowshipSync> custom({
    Expression<String>? id,
    Expression<String>? peerAlias,
    Expression<int>? timestamp,
    Expression<int>? xpAwarded,
    Expression<String>? peerKeyB64,
    Expression<int>? attested,
    Expression<String>? role,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (peerAlias != null) 'peer_alias': peerAlias,
      if (timestamp != null) 'timestamp': timestamp,
      if (xpAwarded != null) 'xp_awarded': xpAwarded,
      if (peerKeyB64 != null) 'peer_key_b64': peerKeyB64,
      if (attested != null) 'attested': attested,
      if (role != null) 'role': role,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FellowshipSyncsCompanion copyWith({
    Value<String>? id,
    Value<String>? peerAlias,
    Value<int>? timestamp,
    Value<int>? xpAwarded,
    Value<String?>? peerKeyB64,
    Value<int>? attested,
    Value<String?>? role,
    Value<int>? rowid,
  }) {
    return FellowshipSyncsCompanion(
      id: id ?? this.id,
      peerAlias: peerAlias ?? this.peerAlias,
      timestamp: timestamp ?? this.timestamp,
      xpAwarded: xpAwarded ?? this.xpAwarded,
      peerKeyB64: peerKeyB64 ?? this.peerKeyB64,
      attested: attested ?? this.attested,
      role: role ?? this.role,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (peerAlias.present) {
      map['peer_alias'] = Variable<String>(peerAlias.value);
    }
    if (timestamp.present) {
      map['timestamp'] = Variable<int>(timestamp.value);
    }
    if (xpAwarded.present) {
      map['xp_awarded'] = Variable<int>(xpAwarded.value);
    }
    if (peerKeyB64.present) {
      map['peer_key_b64'] = Variable<String>(peerKeyB64.value);
    }
    if (attested.present) {
      map['attested'] = Variable<int>(attested.value);
    }
    if (role.present) {
      map['role'] = Variable<String>(role.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FellowshipSyncsCompanion(')
          ..write('id: $id, ')
          ..write('peerAlias: $peerAlias, ')
          ..write('timestamp: $timestamp, ')
          ..write('xpAwarded: $xpAwarded, ')
          ..write('peerKeyB64: $peerKeyB64, ')
          ..write('attested: $attested, ')
          ..write('role: $role, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ActiveRaidsTable extends ActiveRaids
    with TableInfo<$ActiveRaidsTable, ActiveRaid> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ActiveRaidsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bossNameMeta = const VerificationMeta(
    'bossName',
  );
  @override
  late final GeneratedColumn<String> bossName = GeneratedColumn<String>(
    'boss_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _maxHpMeta = const VerificationMeta('maxHp');
  @override
  late final GeneratedColumn<int> maxHp = GeneratedColumn<int>(
    'max_hp',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _currentHpMeta = const VerificationMeta(
    'currentHp',
  );
  @override
  late final GeneratedColumn<int> currentHp = GeneratedColumn<int>(
    'current_hp',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endTimeMeta = const VerificationMeta(
    'endTime',
  );
  @override
  late final GeneratedColumn<int> endTime = GeneratedColumn<int>(
    'end_time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _userContributionMeta = const VerificationMeta(
    'userContribution',
  );
  @override
  late final GeneratedColumn<int> userContribution = GeneratedColumn<int>(
    'user_contribution',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    bossName,
    maxHp,
    currentHp,
    endTime,
    userContribution,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'active_raids';
  @override
  VerificationContext validateIntegrity(
    Insertable<ActiveRaid> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('boss_name')) {
      context.handle(
        _bossNameMeta,
        bossName.isAcceptableOrUnknown(data['boss_name']!, _bossNameMeta),
      );
    } else if (isInserting) {
      context.missing(_bossNameMeta);
    }
    if (data.containsKey('max_hp')) {
      context.handle(
        _maxHpMeta,
        maxHp.isAcceptableOrUnknown(data['max_hp']!, _maxHpMeta),
      );
    } else if (isInserting) {
      context.missing(_maxHpMeta);
    }
    if (data.containsKey('current_hp')) {
      context.handle(
        _currentHpMeta,
        currentHp.isAcceptableOrUnknown(data['current_hp']!, _currentHpMeta),
      );
    } else if (isInserting) {
      context.missing(_currentHpMeta);
    }
    if (data.containsKey('end_time')) {
      context.handle(
        _endTimeMeta,
        endTime.isAcceptableOrUnknown(data['end_time']!, _endTimeMeta),
      );
    } else if (isInserting) {
      context.missing(_endTimeMeta);
    }
    if (data.containsKey('user_contribution')) {
      context.handle(
        _userContributionMeta,
        userContribution.isAcceptableOrUnknown(
          data['user_contribution']!,
          _userContributionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_userContributionMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ActiveRaid map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ActiveRaid(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      bossName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}boss_name'],
      )!,
      maxHp: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}max_hp'],
      )!,
      currentHp: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}current_hp'],
      )!,
      endTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}end_time'],
      )!,
      userContribution: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}user_contribution'],
      )!,
    );
  }

  @override
  $ActiveRaidsTable createAlias(String alias) {
    return $ActiveRaidsTable(attachedDatabase, alias);
  }
}

class ActiveRaid extends DataClass implements Insertable<ActiveRaid> {
  final String id;
  final String bossName;
  final int maxHp;
  final int currentHp;
  final int endTime;
  final int userContribution;
  const ActiveRaid({
    required this.id,
    required this.bossName,
    required this.maxHp,
    required this.currentHp,
    required this.endTime,
    required this.userContribution,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['boss_name'] = Variable<String>(bossName);
    map['max_hp'] = Variable<int>(maxHp);
    map['current_hp'] = Variable<int>(currentHp);
    map['end_time'] = Variable<int>(endTime);
    map['user_contribution'] = Variable<int>(userContribution);
    return map;
  }

  ActiveRaidsCompanion toCompanion(bool nullToAbsent) {
    return ActiveRaidsCompanion(
      id: Value(id),
      bossName: Value(bossName),
      maxHp: Value(maxHp),
      currentHp: Value(currentHp),
      endTime: Value(endTime),
      userContribution: Value(userContribution),
    );
  }

  factory ActiveRaid.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ActiveRaid(
      id: serializer.fromJson<String>(json['id']),
      bossName: serializer.fromJson<String>(json['bossName']),
      maxHp: serializer.fromJson<int>(json['maxHp']),
      currentHp: serializer.fromJson<int>(json['currentHp']),
      endTime: serializer.fromJson<int>(json['endTime']),
      userContribution: serializer.fromJson<int>(json['userContribution']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'bossName': serializer.toJson<String>(bossName),
      'maxHp': serializer.toJson<int>(maxHp),
      'currentHp': serializer.toJson<int>(currentHp),
      'endTime': serializer.toJson<int>(endTime),
      'userContribution': serializer.toJson<int>(userContribution),
    };
  }

  ActiveRaid copyWith({
    String? id,
    String? bossName,
    int? maxHp,
    int? currentHp,
    int? endTime,
    int? userContribution,
  }) => ActiveRaid(
    id: id ?? this.id,
    bossName: bossName ?? this.bossName,
    maxHp: maxHp ?? this.maxHp,
    currentHp: currentHp ?? this.currentHp,
    endTime: endTime ?? this.endTime,
    userContribution: userContribution ?? this.userContribution,
  );
  ActiveRaid copyWithCompanion(ActiveRaidsCompanion data) {
    return ActiveRaid(
      id: data.id.present ? data.id.value : this.id,
      bossName: data.bossName.present ? data.bossName.value : this.bossName,
      maxHp: data.maxHp.present ? data.maxHp.value : this.maxHp,
      currentHp: data.currentHp.present ? data.currentHp.value : this.currentHp,
      endTime: data.endTime.present ? data.endTime.value : this.endTime,
      userContribution: data.userContribution.present
          ? data.userContribution.value
          : this.userContribution,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ActiveRaid(')
          ..write('id: $id, ')
          ..write('bossName: $bossName, ')
          ..write('maxHp: $maxHp, ')
          ..write('currentHp: $currentHp, ')
          ..write('endTime: $endTime, ')
          ..write('userContribution: $userContribution')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, bossName, maxHp, currentHp, endTime, userContribution);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ActiveRaid &&
          other.id == this.id &&
          other.bossName == this.bossName &&
          other.maxHp == this.maxHp &&
          other.currentHp == this.currentHp &&
          other.endTime == this.endTime &&
          other.userContribution == this.userContribution);
}

class ActiveRaidsCompanion extends UpdateCompanion<ActiveRaid> {
  final Value<String> id;
  final Value<String> bossName;
  final Value<int> maxHp;
  final Value<int> currentHp;
  final Value<int> endTime;
  final Value<int> userContribution;
  final Value<int> rowid;
  const ActiveRaidsCompanion({
    this.id = const Value.absent(),
    this.bossName = const Value.absent(),
    this.maxHp = const Value.absent(),
    this.currentHp = const Value.absent(),
    this.endTime = const Value.absent(),
    this.userContribution = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ActiveRaidsCompanion.insert({
    required String id,
    required String bossName,
    required int maxHp,
    required int currentHp,
    required int endTime,
    required int userContribution,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       bossName = Value(bossName),
       maxHp = Value(maxHp),
       currentHp = Value(currentHp),
       endTime = Value(endTime),
       userContribution = Value(userContribution);
  static Insertable<ActiveRaid> custom({
    Expression<String>? id,
    Expression<String>? bossName,
    Expression<int>? maxHp,
    Expression<int>? currentHp,
    Expression<int>? endTime,
    Expression<int>? userContribution,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (bossName != null) 'boss_name': bossName,
      if (maxHp != null) 'max_hp': maxHp,
      if (currentHp != null) 'current_hp': currentHp,
      if (endTime != null) 'end_time': endTime,
      if (userContribution != null) 'user_contribution': userContribution,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ActiveRaidsCompanion copyWith({
    Value<String>? id,
    Value<String>? bossName,
    Value<int>? maxHp,
    Value<int>? currentHp,
    Value<int>? endTime,
    Value<int>? userContribution,
    Value<int>? rowid,
  }) {
    return ActiveRaidsCompanion(
      id: id ?? this.id,
      bossName: bossName ?? this.bossName,
      maxHp: maxHp ?? this.maxHp,
      currentHp: currentHp ?? this.currentHp,
      endTime: endTime ?? this.endTime,
      userContribution: userContribution ?? this.userContribution,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (bossName.present) {
      map['boss_name'] = Variable<String>(bossName.value);
    }
    if (maxHp.present) {
      map['max_hp'] = Variable<int>(maxHp.value);
    }
    if (currentHp.present) {
      map['current_hp'] = Variable<int>(currentHp.value);
    }
    if (endTime.present) {
      map['end_time'] = Variable<int>(endTime.value);
    }
    if (userContribution.present) {
      map['user_contribution'] = Variable<int>(userContribution.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ActiveRaidsCompanion(')
          ..write('id: $id, ')
          ..write('bossName: $bossName, ')
          ..write('maxHp: $maxHp, ')
          ..write('currentHp: $currentHp, ')
          ..write('endTime: $endTime, ')
          ..write('userContribution: $userContribution, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RecoveryActionsTable extends RecoveryActions
    with TableInfo<$RecoveryActionsTable, RecoveryActionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RecoveryActionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _eventIdMeta = const VerificationMeta(
    'eventId',
  );
  @override
  late final GeneratedColumn<String> eventId = GeneratedColumn<String>(
    'event_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _actionTypeMeta = const VerificationMeta(
    'actionType',
  );
  @override
  late final GeneratedColumn<String> actionType = GeneratedColumn<String>(
    'action_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtUtcMsMeta = const VerificationMeta(
    'createdAtUtcMs',
  );
  @override
  late final GeneratedColumn<int> createdAtUtcMs = GeneratedColumn<int>(
    'created_at_utc_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _originMeta = const VerificationMeta('origin');
  @override
  late final GeneratedColumn<String> origin = GeneratedColumn<String>(
    'origin',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _proofTierMeta = const VerificationMeta(
    'proofTier',
  );
  @override
  late final GeneratedColumn<String> proofTier = GeneratedColumn<String>(
    'proof_tier',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _syntheticMeta = const VerificationMeta(
    'synthetic',
  );
  @override
  late final GeneratedColumn<bool> synthetic = GeneratedColumn<bool>(
    'synthetic',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("synthetic" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _redactedMetaJsonMeta = const VerificationMeta(
    'redactedMetaJson',
  );
  @override
  late final GeneratedColumn<String> redactedMetaJson = GeneratedColumn<String>(
    'redacted_meta_json',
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
  @override
  List<GeneratedColumn> get $columns => [
    eventId,
    actionType,
    createdAtUtcMs,
    origin,
    proofTier,
    synthetic,
    redactedMetaJson,
    schemaVersion,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'recovery_actions';
  @override
  VerificationContext validateIntegrity(
    Insertable<RecoveryActionRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('event_id')) {
      context.handle(
        _eventIdMeta,
        eventId.isAcceptableOrUnknown(data['event_id']!, _eventIdMeta),
      );
    } else if (isInserting) {
      context.missing(_eventIdMeta);
    }
    if (data.containsKey('action_type')) {
      context.handle(
        _actionTypeMeta,
        actionType.isAcceptableOrUnknown(data['action_type']!, _actionTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_actionTypeMeta);
    }
    if (data.containsKey('created_at_utc_ms')) {
      context.handle(
        _createdAtUtcMsMeta,
        createdAtUtcMs.isAcceptableOrUnknown(
          data['created_at_utc_ms']!,
          _createdAtUtcMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtUtcMsMeta);
    }
    if (data.containsKey('origin')) {
      context.handle(
        _originMeta,
        origin.isAcceptableOrUnknown(data['origin']!, _originMeta),
      );
    } else if (isInserting) {
      context.missing(_originMeta);
    }
    if (data.containsKey('proof_tier')) {
      context.handle(
        _proofTierMeta,
        proofTier.isAcceptableOrUnknown(data['proof_tier']!, _proofTierMeta),
      );
    } else if (isInserting) {
      context.missing(_proofTierMeta);
    }
    if (data.containsKey('synthetic')) {
      context.handle(
        _syntheticMeta,
        synthetic.isAcceptableOrUnknown(data['synthetic']!, _syntheticMeta),
      );
    }
    if (data.containsKey('redacted_meta_json')) {
      context.handle(
        _redactedMetaJsonMeta,
        redactedMetaJson.isAcceptableOrUnknown(
          data['redacted_meta_json']!,
          _redactedMetaJsonMeta,
        ),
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
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {eventId};
  @override
  RecoveryActionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RecoveryActionRow(
      eventId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}event_id'],
      )!,
      actionType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}action_type'],
      )!,
      createdAtUtcMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_utc_ms'],
      )!,
      origin: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin'],
      )!,
      proofTier: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}proof_tier'],
      )!,
      synthetic: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}synthetic'],
      )!,
      redactedMetaJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}redacted_meta_json'],
      ),
      schemaVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}schema_version'],
      )!,
    );
  }

  @override
  $RecoveryActionsTable createAlias(String alias) {
    return $RecoveryActionsTable(attachedDatabase, alias);
  }
}

class RecoveryActionRow extends DataClass
    implements Insertable<RecoveryActionRow> {
  final String eventId;
  final String actionType;
  final int createdAtUtcMs;
  final String origin;
  final String proofTier;
  final bool synthetic;
  final String? redactedMetaJson;
  final int schemaVersion;
  const RecoveryActionRow({
    required this.eventId,
    required this.actionType,
    required this.createdAtUtcMs,
    required this.origin,
    required this.proofTier,
    required this.synthetic,
    this.redactedMetaJson,
    required this.schemaVersion,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['event_id'] = Variable<String>(eventId);
    map['action_type'] = Variable<String>(actionType);
    map['created_at_utc_ms'] = Variable<int>(createdAtUtcMs);
    map['origin'] = Variable<String>(origin);
    map['proof_tier'] = Variable<String>(proofTier);
    map['synthetic'] = Variable<bool>(synthetic);
    if (!nullToAbsent || redactedMetaJson != null) {
      map['redacted_meta_json'] = Variable<String>(redactedMetaJson);
    }
    map['schema_version'] = Variable<int>(schemaVersion);
    return map;
  }

  RecoveryActionsCompanion toCompanion(bool nullToAbsent) {
    return RecoveryActionsCompanion(
      eventId: Value(eventId),
      actionType: Value(actionType),
      createdAtUtcMs: Value(createdAtUtcMs),
      origin: Value(origin),
      proofTier: Value(proofTier),
      synthetic: Value(synthetic),
      redactedMetaJson: redactedMetaJson == null && nullToAbsent
          ? const Value.absent()
          : Value(redactedMetaJson),
      schemaVersion: Value(schemaVersion),
    );
  }

  factory RecoveryActionRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RecoveryActionRow(
      eventId: serializer.fromJson<String>(json['eventId']),
      actionType: serializer.fromJson<String>(json['actionType']),
      createdAtUtcMs: serializer.fromJson<int>(json['createdAtUtcMs']),
      origin: serializer.fromJson<String>(json['origin']),
      proofTier: serializer.fromJson<String>(json['proofTier']),
      synthetic: serializer.fromJson<bool>(json['synthetic']),
      redactedMetaJson: serializer.fromJson<String?>(json['redactedMetaJson']),
      schemaVersion: serializer.fromJson<int>(json['schemaVersion']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'eventId': serializer.toJson<String>(eventId),
      'actionType': serializer.toJson<String>(actionType),
      'createdAtUtcMs': serializer.toJson<int>(createdAtUtcMs),
      'origin': serializer.toJson<String>(origin),
      'proofTier': serializer.toJson<String>(proofTier),
      'synthetic': serializer.toJson<bool>(synthetic),
      'redactedMetaJson': serializer.toJson<String?>(redactedMetaJson),
      'schemaVersion': serializer.toJson<int>(schemaVersion),
    };
  }

  RecoveryActionRow copyWith({
    String? eventId,
    String? actionType,
    int? createdAtUtcMs,
    String? origin,
    String? proofTier,
    bool? synthetic,
    Value<String?> redactedMetaJson = const Value.absent(),
    int? schemaVersion,
  }) => RecoveryActionRow(
    eventId: eventId ?? this.eventId,
    actionType: actionType ?? this.actionType,
    createdAtUtcMs: createdAtUtcMs ?? this.createdAtUtcMs,
    origin: origin ?? this.origin,
    proofTier: proofTier ?? this.proofTier,
    synthetic: synthetic ?? this.synthetic,
    redactedMetaJson: redactedMetaJson.present
        ? redactedMetaJson.value
        : this.redactedMetaJson,
    schemaVersion: schemaVersion ?? this.schemaVersion,
  );
  RecoveryActionRow copyWithCompanion(RecoveryActionsCompanion data) {
    return RecoveryActionRow(
      eventId: data.eventId.present ? data.eventId.value : this.eventId,
      actionType: data.actionType.present
          ? data.actionType.value
          : this.actionType,
      createdAtUtcMs: data.createdAtUtcMs.present
          ? data.createdAtUtcMs.value
          : this.createdAtUtcMs,
      origin: data.origin.present ? data.origin.value : this.origin,
      proofTier: data.proofTier.present ? data.proofTier.value : this.proofTier,
      synthetic: data.synthetic.present ? data.synthetic.value : this.synthetic,
      redactedMetaJson: data.redactedMetaJson.present
          ? data.redactedMetaJson.value
          : this.redactedMetaJson,
      schemaVersion: data.schemaVersion.present
          ? data.schemaVersion.value
          : this.schemaVersion,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RecoveryActionRow(')
          ..write('eventId: $eventId, ')
          ..write('actionType: $actionType, ')
          ..write('createdAtUtcMs: $createdAtUtcMs, ')
          ..write('origin: $origin, ')
          ..write('proofTier: $proofTier, ')
          ..write('synthetic: $synthetic, ')
          ..write('redactedMetaJson: $redactedMetaJson, ')
          ..write('schemaVersion: $schemaVersion')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    eventId,
    actionType,
    createdAtUtcMs,
    origin,
    proofTier,
    synthetic,
    redactedMetaJson,
    schemaVersion,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RecoveryActionRow &&
          other.eventId == this.eventId &&
          other.actionType == this.actionType &&
          other.createdAtUtcMs == this.createdAtUtcMs &&
          other.origin == this.origin &&
          other.proofTier == this.proofTier &&
          other.synthetic == this.synthetic &&
          other.redactedMetaJson == this.redactedMetaJson &&
          other.schemaVersion == this.schemaVersion);
}

class RecoveryActionsCompanion extends UpdateCompanion<RecoveryActionRow> {
  final Value<String> eventId;
  final Value<String> actionType;
  final Value<int> createdAtUtcMs;
  final Value<String> origin;
  final Value<String> proofTier;
  final Value<bool> synthetic;
  final Value<String?> redactedMetaJson;
  final Value<int> schemaVersion;
  final Value<int> rowid;
  const RecoveryActionsCompanion({
    this.eventId = const Value.absent(),
    this.actionType = const Value.absent(),
    this.createdAtUtcMs = const Value.absent(),
    this.origin = const Value.absent(),
    this.proofTier = const Value.absent(),
    this.synthetic = const Value.absent(),
    this.redactedMetaJson = const Value.absent(),
    this.schemaVersion = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RecoveryActionsCompanion.insert({
    required String eventId,
    required String actionType,
    required int createdAtUtcMs,
    required String origin,
    required String proofTier,
    this.synthetic = const Value.absent(),
    this.redactedMetaJson = const Value.absent(),
    this.schemaVersion = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : eventId = Value(eventId),
       actionType = Value(actionType),
       createdAtUtcMs = Value(createdAtUtcMs),
       origin = Value(origin),
       proofTier = Value(proofTier);
  static Insertable<RecoveryActionRow> custom({
    Expression<String>? eventId,
    Expression<String>? actionType,
    Expression<int>? createdAtUtcMs,
    Expression<String>? origin,
    Expression<String>? proofTier,
    Expression<bool>? synthetic,
    Expression<String>? redactedMetaJson,
    Expression<int>? schemaVersion,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (eventId != null) 'event_id': eventId,
      if (actionType != null) 'action_type': actionType,
      if (createdAtUtcMs != null) 'created_at_utc_ms': createdAtUtcMs,
      if (origin != null) 'origin': origin,
      if (proofTier != null) 'proof_tier': proofTier,
      if (synthetic != null) 'synthetic': synthetic,
      if (redactedMetaJson != null) 'redacted_meta_json': redactedMetaJson,
      if (schemaVersion != null) 'schema_version': schemaVersion,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RecoveryActionsCompanion copyWith({
    Value<String>? eventId,
    Value<String>? actionType,
    Value<int>? createdAtUtcMs,
    Value<String>? origin,
    Value<String>? proofTier,
    Value<bool>? synthetic,
    Value<String?>? redactedMetaJson,
    Value<int>? schemaVersion,
    Value<int>? rowid,
  }) {
    return RecoveryActionsCompanion(
      eventId: eventId ?? this.eventId,
      actionType: actionType ?? this.actionType,
      createdAtUtcMs: createdAtUtcMs ?? this.createdAtUtcMs,
      origin: origin ?? this.origin,
      proofTier: proofTier ?? this.proofTier,
      synthetic: synthetic ?? this.synthetic,
      redactedMetaJson: redactedMetaJson ?? this.redactedMetaJson,
      schemaVersion: schemaVersion ?? this.schemaVersion,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (eventId.present) {
      map['event_id'] = Variable<String>(eventId.value);
    }
    if (actionType.present) {
      map['action_type'] = Variable<String>(actionType.value);
    }
    if (createdAtUtcMs.present) {
      map['created_at_utc_ms'] = Variable<int>(createdAtUtcMs.value);
    }
    if (origin.present) {
      map['origin'] = Variable<String>(origin.value);
    }
    if (proofTier.present) {
      map['proof_tier'] = Variable<String>(proofTier.value);
    }
    if (synthetic.present) {
      map['synthetic'] = Variable<bool>(synthetic.value);
    }
    if (redactedMetaJson.present) {
      map['redacted_meta_json'] = Variable<String>(redactedMetaJson.value);
    }
    if (schemaVersion.present) {
      map['schema_version'] = Variable<int>(schemaVersion.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RecoveryActionsCompanion(')
          ..write('eventId: $eventId, ')
          ..write('actionType: $actionType, ')
          ..write('createdAtUtcMs: $createdAtUtcMs, ')
          ..write('origin: $origin, ')
          ..write('proofTier: $proofTier, ')
          ..write('synthetic: $synthetic, ')
          ..write('redactedMetaJson: $redactedMetaJson, ')
          ..write('schemaVersion: $schemaVersion, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RewardReceiptsTable extends RewardReceipts
    with TableInfo<$RewardReceiptsTable, RewardReceiptRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RewardReceiptsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _eventIdMeta = const VerificationMeta(
    'eventId',
  );
  @override
  late final GeneratedColumn<String> eventId = GeneratedColumn<String>(
    'event_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _xpMeta = const VerificationMeta('xp');
  @override
  late final GeneratedColumn<int> xp = GeneratedColumn<int>(
    'xp',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sparksMeta = const VerificationMeta('sparks');
  @override
  late final GeneratedColumn<int> sparks = GeneratedColumn<int>(
    'sparks',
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
  static const VerificationMeta _policyVersionMeta = const VerificationMeta(
    'policyVersion',
  );
  @override
  late final GeneratedColumn<int> policyVersion = GeneratedColumn<int>(
    'policy_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _awardedAtMeta = const VerificationMeta(
    'awardedAt',
  );
  @override
  late final GeneratedColumn<int> awardedAt = GeneratedColumn<int>(
    'awarded_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    eventId,
    xp,
    sparks,
    status,
    policyVersion,
    awardedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'reward_receipts';
  @override
  VerificationContext validateIntegrity(
    Insertable<RewardReceiptRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('event_id')) {
      context.handle(
        _eventIdMeta,
        eventId.isAcceptableOrUnknown(data['event_id']!, _eventIdMeta),
      );
    } else if (isInserting) {
      context.missing(_eventIdMeta);
    }
    if (data.containsKey('xp')) {
      context.handle(_xpMeta, xp.isAcceptableOrUnknown(data['xp']!, _xpMeta));
    } else if (isInserting) {
      context.missing(_xpMeta);
    }
    if (data.containsKey('sparks')) {
      context.handle(
        _sparksMeta,
        sparks.isAcceptableOrUnknown(data['sparks']!, _sparksMeta),
      );
    } else if (isInserting) {
      context.missing(_sparksMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('policy_version')) {
      context.handle(
        _policyVersionMeta,
        policyVersion.isAcceptableOrUnknown(
          data['policy_version']!,
          _policyVersionMeta,
        ),
      );
    }
    if (data.containsKey('awarded_at')) {
      context.handle(
        _awardedAtMeta,
        awardedAt.isAcceptableOrUnknown(data['awarded_at']!, _awardedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_awardedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {eventId};
  @override
  RewardReceiptRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RewardReceiptRow(
      eventId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}event_id'],
      )!,
      xp: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}xp'],
      )!,
      sparks: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sparks'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      policyVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}policy_version'],
      )!,
      awardedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}awarded_at'],
      )!,
    );
  }

  @override
  $RewardReceiptsTable createAlias(String alias) {
    return $RewardReceiptsTable(attachedDatabase, alias);
  }
}

class RewardReceiptRow extends DataClass
    implements Insertable<RewardReceiptRow> {
  final String eventId;
  final int xp;
  final int sparks;
  final String status;
  final int policyVersion;
  final int awardedAt;
  const RewardReceiptRow({
    required this.eventId,
    required this.xp,
    required this.sparks,
    required this.status,
    required this.policyVersion,
    required this.awardedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['event_id'] = Variable<String>(eventId);
    map['xp'] = Variable<int>(xp);
    map['sparks'] = Variable<int>(sparks);
    map['status'] = Variable<String>(status);
    map['policy_version'] = Variable<int>(policyVersion);
    map['awarded_at'] = Variable<int>(awardedAt);
    return map;
  }

  RewardReceiptsCompanion toCompanion(bool nullToAbsent) {
    return RewardReceiptsCompanion(
      eventId: Value(eventId),
      xp: Value(xp),
      sparks: Value(sparks),
      status: Value(status),
      policyVersion: Value(policyVersion),
      awardedAt: Value(awardedAt),
    );
  }

  factory RewardReceiptRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RewardReceiptRow(
      eventId: serializer.fromJson<String>(json['eventId']),
      xp: serializer.fromJson<int>(json['xp']),
      sparks: serializer.fromJson<int>(json['sparks']),
      status: serializer.fromJson<String>(json['status']),
      policyVersion: serializer.fromJson<int>(json['policyVersion']),
      awardedAt: serializer.fromJson<int>(json['awardedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'eventId': serializer.toJson<String>(eventId),
      'xp': serializer.toJson<int>(xp),
      'sparks': serializer.toJson<int>(sparks),
      'status': serializer.toJson<String>(status),
      'policyVersion': serializer.toJson<int>(policyVersion),
      'awardedAt': serializer.toJson<int>(awardedAt),
    };
  }

  RewardReceiptRow copyWith({
    String? eventId,
    int? xp,
    int? sparks,
    String? status,
    int? policyVersion,
    int? awardedAt,
  }) => RewardReceiptRow(
    eventId: eventId ?? this.eventId,
    xp: xp ?? this.xp,
    sparks: sparks ?? this.sparks,
    status: status ?? this.status,
    policyVersion: policyVersion ?? this.policyVersion,
    awardedAt: awardedAt ?? this.awardedAt,
  );
  RewardReceiptRow copyWithCompanion(RewardReceiptsCompanion data) {
    return RewardReceiptRow(
      eventId: data.eventId.present ? data.eventId.value : this.eventId,
      xp: data.xp.present ? data.xp.value : this.xp,
      sparks: data.sparks.present ? data.sparks.value : this.sparks,
      status: data.status.present ? data.status.value : this.status,
      policyVersion: data.policyVersion.present
          ? data.policyVersion.value
          : this.policyVersion,
      awardedAt: data.awardedAt.present ? data.awardedAt.value : this.awardedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RewardReceiptRow(')
          ..write('eventId: $eventId, ')
          ..write('xp: $xp, ')
          ..write('sparks: $sparks, ')
          ..write('status: $status, ')
          ..write('policyVersion: $policyVersion, ')
          ..write('awardedAt: $awardedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(eventId, xp, sparks, status, policyVersion, awardedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RewardReceiptRow &&
          other.eventId == this.eventId &&
          other.xp == this.xp &&
          other.sparks == this.sparks &&
          other.status == this.status &&
          other.policyVersion == this.policyVersion &&
          other.awardedAt == this.awardedAt);
}

class RewardReceiptsCompanion extends UpdateCompanion<RewardReceiptRow> {
  final Value<String> eventId;
  final Value<int> xp;
  final Value<int> sparks;
  final Value<String> status;
  final Value<int> policyVersion;
  final Value<int> awardedAt;
  final Value<int> rowid;
  const RewardReceiptsCompanion({
    this.eventId = const Value.absent(),
    this.xp = const Value.absent(),
    this.sparks = const Value.absent(),
    this.status = const Value.absent(),
    this.policyVersion = const Value.absent(),
    this.awardedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RewardReceiptsCompanion.insert({
    required String eventId,
    required int xp,
    required int sparks,
    required String status,
    this.policyVersion = const Value.absent(),
    required int awardedAt,
    this.rowid = const Value.absent(),
  }) : eventId = Value(eventId),
       xp = Value(xp),
       sparks = Value(sparks),
       status = Value(status),
       awardedAt = Value(awardedAt);
  static Insertable<RewardReceiptRow> custom({
    Expression<String>? eventId,
    Expression<int>? xp,
    Expression<int>? sparks,
    Expression<String>? status,
    Expression<int>? policyVersion,
    Expression<int>? awardedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (eventId != null) 'event_id': eventId,
      if (xp != null) 'xp': xp,
      if (sparks != null) 'sparks': sparks,
      if (status != null) 'status': status,
      if (policyVersion != null) 'policy_version': policyVersion,
      if (awardedAt != null) 'awarded_at': awardedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RewardReceiptsCompanion copyWith({
    Value<String>? eventId,
    Value<int>? xp,
    Value<int>? sparks,
    Value<String>? status,
    Value<int>? policyVersion,
    Value<int>? awardedAt,
    Value<int>? rowid,
  }) {
    return RewardReceiptsCompanion(
      eventId: eventId ?? this.eventId,
      xp: xp ?? this.xp,
      sparks: sparks ?? this.sparks,
      status: status ?? this.status,
      policyVersion: policyVersion ?? this.policyVersion,
      awardedAt: awardedAt ?? this.awardedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (eventId.present) {
      map['event_id'] = Variable<String>(eventId.value);
    }
    if (xp.present) {
      map['xp'] = Variable<int>(xp.value);
    }
    if (sparks.present) {
      map['sparks'] = Variable<int>(sparks.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (policyVersion.present) {
      map['policy_version'] = Variable<int>(policyVersion.value);
    }
    if (awardedAt.present) {
      map['awarded_at'] = Variable<int>(awardedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RewardReceiptsCompanion(')
          ..write('eventId: $eventId, ')
          ..write('xp: $xp, ')
          ..write('sparks: $sparks, ')
          ..write('status: $status, ')
          ..write('policyVersion: $policyVersion, ')
          ..write('awardedAt: $awardedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RaidDamageReceiptsTable extends RaidDamageReceipts
    with TableInfo<$RaidDamageReceiptsTable, RaidDamageReceiptRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RaidDamageReceiptsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _raidIdMeta = const VerificationMeta('raidId');
  @override
  late final GeneratedColumn<String> raidId = GeneratedColumn<String>(
    'raid_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _eventIdMeta = const VerificationMeta(
    'eventId',
  );
  @override
  late final GeneratedColumn<String> eventId = GeneratedColumn<String>(
    'event_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _damageMeta = const VerificationMeta('damage');
  @override
  late final GeneratedColumn<int> damage = GeneratedColumn<int>(
    'damage',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _appliedAtMeta = const VerificationMeta(
    'appliedAt',
  );
  @override
  late final GeneratedColumn<int> appliedAt = GeneratedColumn<int>(
    'applied_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [raidId, eventId, damage, appliedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'raid_damage_receipts';
  @override
  VerificationContext validateIntegrity(
    Insertable<RaidDamageReceiptRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('raid_id')) {
      context.handle(
        _raidIdMeta,
        raidId.isAcceptableOrUnknown(data['raid_id']!, _raidIdMeta),
      );
    } else if (isInserting) {
      context.missing(_raidIdMeta);
    }
    if (data.containsKey('event_id')) {
      context.handle(
        _eventIdMeta,
        eventId.isAcceptableOrUnknown(data['event_id']!, _eventIdMeta),
      );
    } else if (isInserting) {
      context.missing(_eventIdMeta);
    }
    if (data.containsKey('damage')) {
      context.handle(
        _damageMeta,
        damage.isAcceptableOrUnknown(data['damage']!, _damageMeta),
      );
    } else if (isInserting) {
      context.missing(_damageMeta);
    }
    if (data.containsKey('applied_at')) {
      context.handle(
        _appliedAtMeta,
        appliedAt.isAcceptableOrUnknown(data['applied_at']!, _appliedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_appliedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {raidId, eventId};
  @override
  RaidDamageReceiptRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RaidDamageReceiptRow(
      raidId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}raid_id'],
      )!,
      eventId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}event_id'],
      )!,
      damage: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}damage'],
      )!,
      appliedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}applied_at'],
      )!,
    );
  }

  @override
  $RaidDamageReceiptsTable createAlias(String alias) {
    return $RaidDamageReceiptsTable(attachedDatabase, alias);
  }
}

class RaidDamageReceiptRow extends DataClass
    implements Insertable<RaidDamageReceiptRow> {
  final String raidId;
  final String eventId;
  final int damage;
  final int appliedAt;
  const RaidDamageReceiptRow({
    required this.raidId,
    required this.eventId,
    required this.damage,
    required this.appliedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['raid_id'] = Variable<String>(raidId);
    map['event_id'] = Variable<String>(eventId);
    map['damage'] = Variable<int>(damage);
    map['applied_at'] = Variable<int>(appliedAt);
    return map;
  }

  RaidDamageReceiptsCompanion toCompanion(bool nullToAbsent) {
    return RaidDamageReceiptsCompanion(
      raidId: Value(raidId),
      eventId: Value(eventId),
      damage: Value(damage),
      appliedAt: Value(appliedAt),
    );
  }

  factory RaidDamageReceiptRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RaidDamageReceiptRow(
      raidId: serializer.fromJson<String>(json['raidId']),
      eventId: serializer.fromJson<String>(json['eventId']),
      damage: serializer.fromJson<int>(json['damage']),
      appliedAt: serializer.fromJson<int>(json['appliedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'raidId': serializer.toJson<String>(raidId),
      'eventId': serializer.toJson<String>(eventId),
      'damage': serializer.toJson<int>(damage),
      'appliedAt': serializer.toJson<int>(appliedAt),
    };
  }

  RaidDamageReceiptRow copyWith({
    String? raidId,
    String? eventId,
    int? damage,
    int? appliedAt,
  }) => RaidDamageReceiptRow(
    raidId: raidId ?? this.raidId,
    eventId: eventId ?? this.eventId,
    damage: damage ?? this.damage,
    appliedAt: appliedAt ?? this.appliedAt,
  );
  RaidDamageReceiptRow copyWithCompanion(RaidDamageReceiptsCompanion data) {
    return RaidDamageReceiptRow(
      raidId: data.raidId.present ? data.raidId.value : this.raidId,
      eventId: data.eventId.present ? data.eventId.value : this.eventId,
      damage: data.damage.present ? data.damage.value : this.damage,
      appliedAt: data.appliedAt.present ? data.appliedAt.value : this.appliedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RaidDamageReceiptRow(')
          ..write('raidId: $raidId, ')
          ..write('eventId: $eventId, ')
          ..write('damage: $damage, ')
          ..write('appliedAt: $appliedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(raidId, eventId, damage, appliedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RaidDamageReceiptRow &&
          other.raidId == this.raidId &&
          other.eventId == this.eventId &&
          other.damage == this.damage &&
          other.appliedAt == this.appliedAt);
}

class RaidDamageReceiptsCompanion
    extends UpdateCompanion<RaidDamageReceiptRow> {
  final Value<String> raidId;
  final Value<String> eventId;
  final Value<int> damage;
  final Value<int> appliedAt;
  final Value<int> rowid;
  const RaidDamageReceiptsCompanion({
    this.raidId = const Value.absent(),
    this.eventId = const Value.absent(),
    this.damage = const Value.absent(),
    this.appliedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RaidDamageReceiptsCompanion.insert({
    required String raidId,
    required String eventId,
    required int damage,
    required int appliedAt,
    this.rowid = const Value.absent(),
  }) : raidId = Value(raidId),
       eventId = Value(eventId),
       damage = Value(damage),
       appliedAt = Value(appliedAt);
  static Insertable<RaidDamageReceiptRow> custom({
    Expression<String>? raidId,
    Expression<String>? eventId,
    Expression<int>? damage,
    Expression<int>? appliedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (raidId != null) 'raid_id': raidId,
      if (eventId != null) 'event_id': eventId,
      if (damage != null) 'damage': damage,
      if (appliedAt != null) 'applied_at': appliedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RaidDamageReceiptsCompanion copyWith({
    Value<String>? raidId,
    Value<String>? eventId,
    Value<int>? damage,
    Value<int>? appliedAt,
    Value<int>? rowid,
  }) {
    return RaidDamageReceiptsCompanion(
      raidId: raidId ?? this.raidId,
      eventId: eventId ?? this.eventId,
      damage: damage ?? this.damage,
      appliedAt: appliedAt ?? this.appliedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (raidId.present) {
      map['raid_id'] = Variable<String>(raidId.value);
    }
    if (eventId.present) {
      map['event_id'] = Variable<String>(eventId.value);
    }
    if (damage.present) {
      map['damage'] = Variable<int>(damage.value);
    }
    if (appliedAt.present) {
      map['applied_at'] = Variable<int>(appliedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RaidDamageReceiptsCompanion(')
          ..write('raidId: $raidId, ')
          ..write('eventId: $eventId, ')
          ..write('damage: $damage, ')
          ..write('appliedAt: $appliedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RaidVictoryReceiptsTable extends RaidVictoryReceipts
    with TableInfo<$RaidVictoryReceiptsTable, RaidVictoryReceiptRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RaidVictoryReceiptsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _raidIdMeta = const VerificationMeta('raidId');
  @override
  late final GeneratedColumn<String> raidId = GeneratedColumn<String>(
    'raid_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _victoryXpMeta = const VerificationMeta(
    'victoryXp',
  );
  @override
  late final GeneratedColumn<int> victoryXp = GeneratedColumn<int>(
    'victory_xp',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _awardedAtMeta = const VerificationMeta(
    'awardedAt',
  );
  @override
  late final GeneratedColumn<int> awardedAt = GeneratedColumn<int>(
    'awarded_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [raidId, victoryXp, awardedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'raid_victory_receipts';
  @override
  VerificationContext validateIntegrity(
    Insertable<RaidVictoryReceiptRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('raid_id')) {
      context.handle(
        _raidIdMeta,
        raidId.isAcceptableOrUnknown(data['raid_id']!, _raidIdMeta),
      );
    } else if (isInserting) {
      context.missing(_raidIdMeta);
    }
    if (data.containsKey('victory_xp')) {
      context.handle(
        _victoryXpMeta,
        victoryXp.isAcceptableOrUnknown(data['victory_xp']!, _victoryXpMeta),
      );
    } else if (isInserting) {
      context.missing(_victoryXpMeta);
    }
    if (data.containsKey('awarded_at')) {
      context.handle(
        _awardedAtMeta,
        awardedAt.isAcceptableOrUnknown(data['awarded_at']!, _awardedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_awardedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {raidId};
  @override
  RaidVictoryReceiptRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RaidVictoryReceiptRow(
      raidId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}raid_id'],
      )!,
      victoryXp: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}victory_xp'],
      )!,
      awardedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}awarded_at'],
      )!,
    );
  }

  @override
  $RaidVictoryReceiptsTable createAlias(String alias) {
    return $RaidVictoryReceiptsTable(attachedDatabase, alias);
  }
}

class RaidVictoryReceiptRow extends DataClass
    implements Insertable<RaidVictoryReceiptRow> {
  final String raidId;
  final int victoryXp;
  final int awardedAt;
  const RaidVictoryReceiptRow({
    required this.raidId,
    required this.victoryXp,
    required this.awardedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['raid_id'] = Variable<String>(raidId);
    map['victory_xp'] = Variable<int>(victoryXp);
    map['awarded_at'] = Variable<int>(awardedAt);
    return map;
  }

  RaidVictoryReceiptsCompanion toCompanion(bool nullToAbsent) {
    return RaidVictoryReceiptsCompanion(
      raidId: Value(raidId),
      victoryXp: Value(victoryXp),
      awardedAt: Value(awardedAt),
    );
  }

  factory RaidVictoryReceiptRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RaidVictoryReceiptRow(
      raidId: serializer.fromJson<String>(json['raidId']),
      victoryXp: serializer.fromJson<int>(json['victoryXp']),
      awardedAt: serializer.fromJson<int>(json['awardedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'raidId': serializer.toJson<String>(raidId),
      'victoryXp': serializer.toJson<int>(victoryXp),
      'awardedAt': serializer.toJson<int>(awardedAt),
    };
  }

  RaidVictoryReceiptRow copyWith({
    String? raidId,
    int? victoryXp,
    int? awardedAt,
  }) => RaidVictoryReceiptRow(
    raidId: raidId ?? this.raidId,
    victoryXp: victoryXp ?? this.victoryXp,
    awardedAt: awardedAt ?? this.awardedAt,
  );
  RaidVictoryReceiptRow copyWithCompanion(RaidVictoryReceiptsCompanion data) {
    return RaidVictoryReceiptRow(
      raidId: data.raidId.present ? data.raidId.value : this.raidId,
      victoryXp: data.victoryXp.present ? data.victoryXp.value : this.victoryXp,
      awardedAt: data.awardedAt.present ? data.awardedAt.value : this.awardedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RaidVictoryReceiptRow(')
          ..write('raidId: $raidId, ')
          ..write('victoryXp: $victoryXp, ')
          ..write('awardedAt: $awardedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(raidId, victoryXp, awardedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RaidVictoryReceiptRow &&
          other.raidId == this.raidId &&
          other.victoryXp == this.victoryXp &&
          other.awardedAt == this.awardedAt);
}

class RaidVictoryReceiptsCompanion
    extends UpdateCompanion<RaidVictoryReceiptRow> {
  final Value<String> raidId;
  final Value<int> victoryXp;
  final Value<int> awardedAt;
  final Value<int> rowid;
  const RaidVictoryReceiptsCompanion({
    this.raidId = const Value.absent(),
    this.victoryXp = const Value.absent(),
    this.awardedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RaidVictoryReceiptsCompanion.insert({
    required String raidId,
    required int victoryXp,
    required int awardedAt,
    this.rowid = const Value.absent(),
  }) : raidId = Value(raidId),
       victoryXp = Value(victoryXp),
       awardedAt = Value(awardedAt);
  static Insertable<RaidVictoryReceiptRow> custom({
    Expression<String>? raidId,
    Expression<int>? victoryXp,
    Expression<int>? awardedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (raidId != null) 'raid_id': raidId,
      if (victoryXp != null) 'victory_xp': victoryXp,
      if (awardedAt != null) 'awarded_at': awardedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RaidVictoryReceiptsCompanion copyWith({
    Value<String>? raidId,
    Value<int>? victoryXp,
    Value<int>? awardedAt,
    Value<int>? rowid,
  }) {
    return RaidVictoryReceiptsCompanion(
      raidId: raidId ?? this.raidId,
      victoryXp: victoryXp ?? this.victoryXp,
      awardedAt: awardedAt ?? this.awardedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (raidId.present) {
      map['raid_id'] = Variable<String>(raidId.value);
    }
    if (victoryXp.present) {
      map['victory_xp'] = Variable<int>(victoryXp.value);
    }
    if (awardedAt.present) {
      map['awarded_at'] = Variable<int>(awardedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RaidVictoryReceiptsCompanion(')
          ..write('raidId: $raidId, ')
          ..write('victoryXp: $victoryXp, ')
          ..write('awardedAt: $awardedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CircleOutboxEntriesTable extends CircleOutboxEntries
    with TableInfo<$CircleOutboxEntriesTable, CircleOutboxEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CircleOutboxEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _outboxIdMeta = const VerificationMeta(
    'outboxId',
  );
  @override
  late final GeneratedColumn<String> outboxId = GeneratedColumn<String>(
    'outbox_id',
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
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtUtcMsMeta = const VerificationMeta(
    'createdAtUtcMs',
  );
  @override
  late final GeneratedColumn<int> createdAtUtcMs = GeneratedColumn<int>(
    'created_at_utc_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastAttemptUtcMsMeta = const VerificationMeta(
    'lastAttemptUtcMs',
  );
  @override
  late final GeneratedColumn<int> lastAttemptUtcMs = GeneratedColumn<int>(
    'last_attempt_utc_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _errorMessageMeta = const VerificationMeta(
    'errorMessage',
  );
  @override
  late final GeneratedColumn<String> errorMessage = GeneratedColumn<String>(
    'error_message',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _attemptCountMeta = const VerificationMeta(
    'attemptCount',
  );
  @override
  late final GeneratedColumn<int> attemptCount = GeneratedColumn<int>(
    'attempt_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    outboxId,
    eventType,
    payloadJson,
    status,
    createdAtUtcMs,
    lastAttemptUtcMs,
    errorMessage,
    attemptCount,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'circle_outbox_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<CircleOutboxEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('outbox_id')) {
      context.handle(
        _outboxIdMeta,
        outboxId.isAcceptableOrUnknown(data['outbox_id']!, _outboxIdMeta),
      );
    } else if (isInserting) {
      context.missing(_outboxIdMeta);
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
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('created_at_utc_ms')) {
      context.handle(
        _createdAtUtcMsMeta,
        createdAtUtcMs.isAcceptableOrUnknown(
          data['created_at_utc_ms']!,
          _createdAtUtcMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtUtcMsMeta);
    }
    if (data.containsKey('last_attempt_utc_ms')) {
      context.handle(
        _lastAttemptUtcMsMeta,
        lastAttemptUtcMs.isAcceptableOrUnknown(
          data['last_attempt_utc_ms']!,
          _lastAttemptUtcMsMeta,
        ),
      );
    }
    if (data.containsKey('error_message')) {
      context.handle(
        _errorMessageMeta,
        errorMessage.isAcceptableOrUnknown(
          data['error_message']!,
          _errorMessageMeta,
        ),
      );
    }
    if (data.containsKey('attempt_count')) {
      context.handle(
        _attemptCountMeta,
        attemptCount.isAcceptableOrUnknown(
          data['attempt_count']!,
          _attemptCountMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {outboxId};
  @override
  CircleOutboxEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CircleOutboxEntry(
      outboxId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}outbox_id'],
      )!,
      eventType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}event_type'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      createdAtUtcMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_utc_ms'],
      )!,
      lastAttemptUtcMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_attempt_utc_ms'],
      ),
      errorMessage: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}error_message'],
      ),
      attemptCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempt_count'],
      )!,
    );
  }

  @override
  $CircleOutboxEntriesTable createAlias(String alias) {
    return $CircleOutboxEntriesTable(attachedDatabase, alias);
  }
}

class CircleOutboxEntry extends DataClass
    implements Insertable<CircleOutboxEntry> {
  final String outboxId;
  final String eventType;
  final String payloadJson;
  final String status;
  final int createdAtUtcMs;
  final int? lastAttemptUtcMs;
  final String? errorMessage;
  final int attemptCount;
  const CircleOutboxEntry({
    required this.outboxId,
    required this.eventType,
    required this.payloadJson,
    required this.status,
    required this.createdAtUtcMs,
    this.lastAttemptUtcMs,
    this.errorMessage,
    required this.attemptCount,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['outbox_id'] = Variable<String>(outboxId);
    map['event_type'] = Variable<String>(eventType);
    map['payload_json'] = Variable<String>(payloadJson);
    map['status'] = Variable<String>(status);
    map['created_at_utc_ms'] = Variable<int>(createdAtUtcMs);
    if (!nullToAbsent || lastAttemptUtcMs != null) {
      map['last_attempt_utc_ms'] = Variable<int>(lastAttemptUtcMs);
    }
    if (!nullToAbsent || errorMessage != null) {
      map['error_message'] = Variable<String>(errorMessage);
    }
    map['attempt_count'] = Variable<int>(attemptCount);
    return map;
  }

  CircleOutboxEntriesCompanion toCompanion(bool nullToAbsent) {
    return CircleOutboxEntriesCompanion(
      outboxId: Value(outboxId),
      eventType: Value(eventType),
      payloadJson: Value(payloadJson),
      status: Value(status),
      createdAtUtcMs: Value(createdAtUtcMs),
      lastAttemptUtcMs: lastAttemptUtcMs == null && nullToAbsent
          ? const Value.absent()
          : Value(lastAttemptUtcMs),
      errorMessage: errorMessage == null && nullToAbsent
          ? const Value.absent()
          : Value(errorMessage),
      attemptCount: Value(attemptCount),
    );
  }

  factory CircleOutboxEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CircleOutboxEntry(
      outboxId: serializer.fromJson<String>(json['outboxId']),
      eventType: serializer.fromJson<String>(json['eventType']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      status: serializer.fromJson<String>(json['status']),
      createdAtUtcMs: serializer.fromJson<int>(json['createdAtUtcMs']),
      lastAttemptUtcMs: serializer.fromJson<int?>(json['lastAttemptUtcMs']),
      errorMessage: serializer.fromJson<String?>(json['errorMessage']),
      attemptCount: serializer.fromJson<int>(json['attemptCount']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'outboxId': serializer.toJson<String>(outboxId),
      'eventType': serializer.toJson<String>(eventType),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'status': serializer.toJson<String>(status),
      'createdAtUtcMs': serializer.toJson<int>(createdAtUtcMs),
      'lastAttemptUtcMs': serializer.toJson<int?>(lastAttemptUtcMs),
      'errorMessage': serializer.toJson<String?>(errorMessage),
      'attemptCount': serializer.toJson<int>(attemptCount),
    };
  }

  CircleOutboxEntry copyWith({
    String? outboxId,
    String? eventType,
    String? payloadJson,
    String? status,
    int? createdAtUtcMs,
    Value<int?> lastAttemptUtcMs = const Value.absent(),
    Value<String?> errorMessage = const Value.absent(),
    int? attemptCount,
  }) => CircleOutboxEntry(
    outboxId: outboxId ?? this.outboxId,
    eventType: eventType ?? this.eventType,
    payloadJson: payloadJson ?? this.payloadJson,
    status: status ?? this.status,
    createdAtUtcMs: createdAtUtcMs ?? this.createdAtUtcMs,
    lastAttemptUtcMs: lastAttemptUtcMs.present
        ? lastAttemptUtcMs.value
        : this.lastAttemptUtcMs,
    errorMessage: errorMessage.present ? errorMessage.value : this.errorMessage,
    attemptCount: attemptCount ?? this.attemptCount,
  );
  CircleOutboxEntry copyWithCompanion(CircleOutboxEntriesCompanion data) {
    return CircleOutboxEntry(
      outboxId: data.outboxId.present ? data.outboxId.value : this.outboxId,
      eventType: data.eventType.present ? data.eventType.value : this.eventType,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      status: data.status.present ? data.status.value : this.status,
      createdAtUtcMs: data.createdAtUtcMs.present
          ? data.createdAtUtcMs.value
          : this.createdAtUtcMs,
      lastAttemptUtcMs: data.lastAttemptUtcMs.present
          ? data.lastAttemptUtcMs.value
          : this.lastAttemptUtcMs,
      errorMessage: data.errorMessage.present
          ? data.errorMessage.value
          : this.errorMessage,
      attemptCount: data.attemptCount.present
          ? data.attemptCount.value
          : this.attemptCount,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CircleOutboxEntry(')
          ..write('outboxId: $outboxId, ')
          ..write('eventType: $eventType, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('status: $status, ')
          ..write('createdAtUtcMs: $createdAtUtcMs, ')
          ..write('lastAttemptUtcMs: $lastAttemptUtcMs, ')
          ..write('errorMessage: $errorMessage, ')
          ..write('attemptCount: $attemptCount')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    outboxId,
    eventType,
    payloadJson,
    status,
    createdAtUtcMs,
    lastAttemptUtcMs,
    errorMessage,
    attemptCount,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CircleOutboxEntry &&
          other.outboxId == this.outboxId &&
          other.eventType == this.eventType &&
          other.payloadJson == this.payloadJson &&
          other.status == this.status &&
          other.createdAtUtcMs == this.createdAtUtcMs &&
          other.lastAttemptUtcMs == this.lastAttemptUtcMs &&
          other.errorMessage == this.errorMessage &&
          other.attemptCount == this.attemptCount);
}

class CircleOutboxEntriesCompanion extends UpdateCompanion<CircleOutboxEntry> {
  final Value<String> outboxId;
  final Value<String> eventType;
  final Value<String> payloadJson;
  final Value<String> status;
  final Value<int> createdAtUtcMs;
  final Value<int?> lastAttemptUtcMs;
  final Value<String?> errorMessage;
  final Value<int> attemptCount;
  final Value<int> rowid;
  const CircleOutboxEntriesCompanion({
    this.outboxId = const Value.absent(),
    this.eventType = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.status = const Value.absent(),
    this.createdAtUtcMs = const Value.absent(),
    this.lastAttemptUtcMs = const Value.absent(),
    this.errorMessage = const Value.absent(),
    this.attemptCount = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CircleOutboxEntriesCompanion.insert({
    required String outboxId,
    required String eventType,
    required String payloadJson,
    required String status,
    required int createdAtUtcMs,
    this.lastAttemptUtcMs = const Value.absent(),
    this.errorMessage = const Value.absent(),
    this.attemptCount = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : outboxId = Value(outboxId),
       eventType = Value(eventType),
       payloadJson = Value(payloadJson),
       status = Value(status),
       createdAtUtcMs = Value(createdAtUtcMs);
  static Insertable<CircleOutboxEntry> custom({
    Expression<String>? outboxId,
    Expression<String>? eventType,
    Expression<String>? payloadJson,
    Expression<String>? status,
    Expression<int>? createdAtUtcMs,
    Expression<int>? lastAttemptUtcMs,
    Expression<String>? errorMessage,
    Expression<int>? attemptCount,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (outboxId != null) 'outbox_id': outboxId,
      if (eventType != null) 'event_type': eventType,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (status != null) 'status': status,
      if (createdAtUtcMs != null) 'created_at_utc_ms': createdAtUtcMs,
      if (lastAttemptUtcMs != null) 'last_attempt_utc_ms': lastAttemptUtcMs,
      if (errorMessage != null) 'error_message': errorMessage,
      if (attemptCount != null) 'attempt_count': attemptCount,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CircleOutboxEntriesCompanion copyWith({
    Value<String>? outboxId,
    Value<String>? eventType,
    Value<String>? payloadJson,
    Value<String>? status,
    Value<int>? createdAtUtcMs,
    Value<int?>? lastAttemptUtcMs,
    Value<String?>? errorMessage,
    Value<int>? attemptCount,
    Value<int>? rowid,
  }) {
    return CircleOutboxEntriesCompanion(
      outboxId: outboxId ?? this.outboxId,
      eventType: eventType ?? this.eventType,
      payloadJson: payloadJson ?? this.payloadJson,
      status: status ?? this.status,
      createdAtUtcMs: createdAtUtcMs ?? this.createdAtUtcMs,
      lastAttemptUtcMs: lastAttemptUtcMs ?? this.lastAttemptUtcMs,
      errorMessage: errorMessage ?? this.errorMessage,
      attemptCount: attemptCount ?? this.attemptCount,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (outboxId.present) {
      map['outbox_id'] = Variable<String>(outboxId.value);
    }
    if (eventType.present) {
      map['event_type'] = Variable<String>(eventType.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (createdAtUtcMs.present) {
      map['created_at_utc_ms'] = Variable<int>(createdAtUtcMs.value);
    }
    if (lastAttemptUtcMs.present) {
      map['last_attempt_utc_ms'] = Variable<int>(lastAttemptUtcMs.value);
    }
    if (errorMessage.present) {
      map['error_message'] = Variable<String>(errorMessage.value);
    }
    if (attemptCount.present) {
      map['attempt_count'] = Variable<int>(attemptCount.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CircleOutboxEntriesCompanion(')
          ..write('outboxId: $outboxId, ')
          ..write('eventType: $eventType, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('status: $status, ')
          ..write('createdAtUtcMs: $createdAtUtcMs, ')
          ..write('lastAttemptUtcMs: $lastAttemptUtcMs, ')
          ..write('errorMessage: $errorMessage, ')
          ..write('attemptCount: $attemptCount, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CravingLogsTable extends CravingLogs
    with TableInfo<$CravingLogsTable, CravingLogRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CravingLogsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtUtcMsMeta = const VerificationMeta(
    'createdAtUtcMs',
  );
  @override
  late final GeneratedColumn<int> createdAtUtcMs = GeneratedColumn<int>(
    'created_at_utc_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _substanceMeta = const VerificationMeta(
    'substance',
  );
  @override
  late final GeneratedColumn<String> substance = GeneratedColumn<String>(
    'substance',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('General'),
  );
  static const VerificationMeta _intensityBeforeMeta = const VerificationMeta(
    'intensityBefore',
  );
  @override
  late final GeneratedColumn<int> intensityBefore = GeneratedColumn<int>(
    'intensity_before',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _intensityAfterMeta = const VerificationMeta(
    'intensityAfter',
  );
  @override
  late final GeneratedColumn<int> intensityAfter = GeneratedColumn<int>(
    'intensity_after',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _haltFlagsJsonMeta = const VerificationMeta(
    'haltFlagsJson',
  );
  @override
  late final GeneratedColumn<String> haltFlagsJson = GeneratedColumn<String>(
    'halt_flags_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _copingToolMeta = const VerificationMeta(
    'copingTool',
  );
  @override
  late final GeneratedColumn<String> copingTool = GeneratedColumn<String>(
    'coping_tool',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('urge_surf'),
  );
  static const VerificationMeta _surfSecondsMeta = const VerificationMeta(
    'surfSeconds',
  );
  @override
  late final GeneratedColumn<int> surfSeconds = GeneratedColumn<int>(
    'surf_seconds',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _noteEncryptedMeta = const VerificationMeta(
    'noteEncrypted',
  );
  @override
  late final GeneratedColumn<String> noteEncrypted = GeneratedColumn<String>(
    'note_encrypted',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    createdAtUtcMs,
    substance,
    intensityBefore,
    intensityAfter,
    haltFlagsJson,
    copingTool,
    surfSeconds,
    noteEncrypted,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'craving_logs';
  @override
  VerificationContext validateIntegrity(
    Insertable<CravingLogRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('created_at_utc_ms')) {
      context.handle(
        _createdAtUtcMsMeta,
        createdAtUtcMs.isAcceptableOrUnknown(
          data['created_at_utc_ms']!,
          _createdAtUtcMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtUtcMsMeta);
    }
    if (data.containsKey('substance')) {
      context.handle(
        _substanceMeta,
        substance.isAcceptableOrUnknown(data['substance']!, _substanceMeta),
      );
    }
    if (data.containsKey('intensity_before')) {
      context.handle(
        _intensityBeforeMeta,
        intensityBefore.isAcceptableOrUnknown(
          data['intensity_before']!,
          _intensityBeforeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_intensityBeforeMeta);
    }
    if (data.containsKey('intensity_after')) {
      context.handle(
        _intensityAfterMeta,
        intensityAfter.isAcceptableOrUnknown(
          data['intensity_after']!,
          _intensityAfterMeta,
        ),
      );
    }
    if (data.containsKey('halt_flags_json')) {
      context.handle(
        _haltFlagsJsonMeta,
        haltFlagsJson.isAcceptableOrUnknown(
          data['halt_flags_json']!,
          _haltFlagsJsonMeta,
        ),
      );
    }
    if (data.containsKey('coping_tool')) {
      context.handle(
        _copingToolMeta,
        copingTool.isAcceptableOrUnknown(data['coping_tool']!, _copingToolMeta),
      );
    }
    if (data.containsKey('surf_seconds')) {
      context.handle(
        _surfSecondsMeta,
        surfSeconds.isAcceptableOrUnknown(
          data['surf_seconds']!,
          _surfSecondsMeta,
        ),
      );
    }
    if (data.containsKey('note_encrypted')) {
      context.handle(
        _noteEncryptedMeta,
        noteEncrypted.isAcceptableOrUnknown(
          data['note_encrypted']!,
          _noteEncryptedMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CravingLogRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CravingLogRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      createdAtUtcMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_utc_ms'],
      )!,
      substance: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}substance'],
      )!,
      intensityBefore: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}intensity_before'],
      )!,
      intensityAfter: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}intensity_after'],
      ),
      haltFlagsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}halt_flags_json'],
      )!,
      copingTool: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}coping_tool'],
      )!,
      surfSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}surf_seconds'],
      )!,
      noteEncrypted: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note_encrypted'],
      )!,
    );
  }

  @override
  $CravingLogsTable createAlias(String alias) {
    return $CravingLogsTable(attachedDatabase, alias);
  }
}

class CravingLogRow extends DataClass implements Insertable<CravingLogRow> {
  final String id;
  final int createdAtUtcMs;
  final String substance;
  final int intensityBefore;
  final int? intensityAfter;
  final String haltFlagsJson;
  final String copingTool;
  final int surfSeconds;
  final String noteEncrypted;
  const CravingLogRow({
    required this.id,
    required this.createdAtUtcMs,
    required this.substance,
    required this.intensityBefore,
    this.intensityAfter,
    required this.haltFlagsJson,
    required this.copingTool,
    required this.surfSeconds,
    required this.noteEncrypted,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['created_at_utc_ms'] = Variable<int>(createdAtUtcMs);
    map['substance'] = Variable<String>(substance);
    map['intensity_before'] = Variable<int>(intensityBefore);
    if (!nullToAbsent || intensityAfter != null) {
      map['intensity_after'] = Variable<int>(intensityAfter);
    }
    map['halt_flags_json'] = Variable<String>(haltFlagsJson);
    map['coping_tool'] = Variable<String>(copingTool);
    map['surf_seconds'] = Variable<int>(surfSeconds);
    map['note_encrypted'] = Variable<String>(noteEncrypted);
    return map;
  }

  CravingLogsCompanion toCompanion(bool nullToAbsent) {
    return CravingLogsCompanion(
      id: Value(id),
      createdAtUtcMs: Value(createdAtUtcMs),
      substance: Value(substance),
      intensityBefore: Value(intensityBefore),
      intensityAfter: intensityAfter == null && nullToAbsent
          ? const Value.absent()
          : Value(intensityAfter),
      haltFlagsJson: Value(haltFlagsJson),
      copingTool: Value(copingTool),
      surfSeconds: Value(surfSeconds),
      noteEncrypted: Value(noteEncrypted),
    );
  }

  factory CravingLogRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CravingLogRow(
      id: serializer.fromJson<String>(json['id']),
      createdAtUtcMs: serializer.fromJson<int>(json['createdAtUtcMs']),
      substance: serializer.fromJson<String>(json['substance']),
      intensityBefore: serializer.fromJson<int>(json['intensityBefore']),
      intensityAfter: serializer.fromJson<int?>(json['intensityAfter']),
      haltFlagsJson: serializer.fromJson<String>(json['haltFlagsJson']),
      copingTool: serializer.fromJson<String>(json['copingTool']),
      surfSeconds: serializer.fromJson<int>(json['surfSeconds']),
      noteEncrypted: serializer.fromJson<String>(json['noteEncrypted']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'createdAtUtcMs': serializer.toJson<int>(createdAtUtcMs),
      'substance': serializer.toJson<String>(substance),
      'intensityBefore': serializer.toJson<int>(intensityBefore),
      'intensityAfter': serializer.toJson<int?>(intensityAfter),
      'haltFlagsJson': serializer.toJson<String>(haltFlagsJson),
      'copingTool': serializer.toJson<String>(copingTool),
      'surfSeconds': serializer.toJson<int>(surfSeconds),
      'noteEncrypted': serializer.toJson<String>(noteEncrypted),
    };
  }

  CravingLogRow copyWith({
    String? id,
    int? createdAtUtcMs,
    String? substance,
    int? intensityBefore,
    Value<int?> intensityAfter = const Value.absent(),
    String? haltFlagsJson,
    String? copingTool,
    int? surfSeconds,
    String? noteEncrypted,
  }) => CravingLogRow(
    id: id ?? this.id,
    createdAtUtcMs: createdAtUtcMs ?? this.createdAtUtcMs,
    substance: substance ?? this.substance,
    intensityBefore: intensityBefore ?? this.intensityBefore,
    intensityAfter: intensityAfter.present
        ? intensityAfter.value
        : this.intensityAfter,
    haltFlagsJson: haltFlagsJson ?? this.haltFlagsJson,
    copingTool: copingTool ?? this.copingTool,
    surfSeconds: surfSeconds ?? this.surfSeconds,
    noteEncrypted: noteEncrypted ?? this.noteEncrypted,
  );
  CravingLogRow copyWithCompanion(CravingLogsCompanion data) {
    return CravingLogRow(
      id: data.id.present ? data.id.value : this.id,
      createdAtUtcMs: data.createdAtUtcMs.present
          ? data.createdAtUtcMs.value
          : this.createdAtUtcMs,
      substance: data.substance.present ? data.substance.value : this.substance,
      intensityBefore: data.intensityBefore.present
          ? data.intensityBefore.value
          : this.intensityBefore,
      intensityAfter: data.intensityAfter.present
          ? data.intensityAfter.value
          : this.intensityAfter,
      haltFlagsJson: data.haltFlagsJson.present
          ? data.haltFlagsJson.value
          : this.haltFlagsJson,
      copingTool: data.copingTool.present
          ? data.copingTool.value
          : this.copingTool,
      surfSeconds: data.surfSeconds.present
          ? data.surfSeconds.value
          : this.surfSeconds,
      noteEncrypted: data.noteEncrypted.present
          ? data.noteEncrypted.value
          : this.noteEncrypted,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CravingLogRow(')
          ..write('id: $id, ')
          ..write('createdAtUtcMs: $createdAtUtcMs, ')
          ..write('substance: $substance, ')
          ..write('intensityBefore: $intensityBefore, ')
          ..write('intensityAfter: $intensityAfter, ')
          ..write('haltFlagsJson: $haltFlagsJson, ')
          ..write('copingTool: $copingTool, ')
          ..write('surfSeconds: $surfSeconds, ')
          ..write('noteEncrypted: $noteEncrypted')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    createdAtUtcMs,
    substance,
    intensityBefore,
    intensityAfter,
    haltFlagsJson,
    copingTool,
    surfSeconds,
    noteEncrypted,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CravingLogRow &&
          other.id == this.id &&
          other.createdAtUtcMs == this.createdAtUtcMs &&
          other.substance == this.substance &&
          other.intensityBefore == this.intensityBefore &&
          other.intensityAfter == this.intensityAfter &&
          other.haltFlagsJson == this.haltFlagsJson &&
          other.copingTool == this.copingTool &&
          other.surfSeconds == this.surfSeconds &&
          other.noteEncrypted == this.noteEncrypted);
}

class CravingLogsCompanion extends UpdateCompanion<CravingLogRow> {
  final Value<String> id;
  final Value<int> createdAtUtcMs;
  final Value<String> substance;
  final Value<int> intensityBefore;
  final Value<int?> intensityAfter;
  final Value<String> haltFlagsJson;
  final Value<String> copingTool;
  final Value<int> surfSeconds;
  final Value<String> noteEncrypted;
  final Value<int> rowid;
  const CravingLogsCompanion({
    this.id = const Value.absent(),
    this.createdAtUtcMs = const Value.absent(),
    this.substance = const Value.absent(),
    this.intensityBefore = const Value.absent(),
    this.intensityAfter = const Value.absent(),
    this.haltFlagsJson = const Value.absent(),
    this.copingTool = const Value.absent(),
    this.surfSeconds = const Value.absent(),
    this.noteEncrypted = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CravingLogsCompanion.insert({
    required String id,
    required int createdAtUtcMs,
    this.substance = const Value.absent(),
    required int intensityBefore,
    this.intensityAfter = const Value.absent(),
    this.haltFlagsJson = const Value.absent(),
    this.copingTool = const Value.absent(),
    this.surfSeconds = const Value.absent(),
    this.noteEncrypted = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       createdAtUtcMs = Value(createdAtUtcMs),
       intensityBefore = Value(intensityBefore);
  static Insertable<CravingLogRow> custom({
    Expression<String>? id,
    Expression<int>? createdAtUtcMs,
    Expression<String>? substance,
    Expression<int>? intensityBefore,
    Expression<int>? intensityAfter,
    Expression<String>? haltFlagsJson,
    Expression<String>? copingTool,
    Expression<int>? surfSeconds,
    Expression<String>? noteEncrypted,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (createdAtUtcMs != null) 'created_at_utc_ms': createdAtUtcMs,
      if (substance != null) 'substance': substance,
      if (intensityBefore != null) 'intensity_before': intensityBefore,
      if (intensityAfter != null) 'intensity_after': intensityAfter,
      if (haltFlagsJson != null) 'halt_flags_json': haltFlagsJson,
      if (copingTool != null) 'coping_tool': copingTool,
      if (surfSeconds != null) 'surf_seconds': surfSeconds,
      if (noteEncrypted != null) 'note_encrypted': noteEncrypted,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CravingLogsCompanion copyWith({
    Value<String>? id,
    Value<int>? createdAtUtcMs,
    Value<String>? substance,
    Value<int>? intensityBefore,
    Value<int?>? intensityAfter,
    Value<String>? haltFlagsJson,
    Value<String>? copingTool,
    Value<int>? surfSeconds,
    Value<String>? noteEncrypted,
    Value<int>? rowid,
  }) {
    return CravingLogsCompanion(
      id: id ?? this.id,
      createdAtUtcMs: createdAtUtcMs ?? this.createdAtUtcMs,
      substance: substance ?? this.substance,
      intensityBefore: intensityBefore ?? this.intensityBefore,
      intensityAfter: intensityAfter ?? this.intensityAfter,
      haltFlagsJson: haltFlagsJson ?? this.haltFlagsJson,
      copingTool: copingTool ?? this.copingTool,
      surfSeconds: surfSeconds ?? this.surfSeconds,
      noteEncrypted: noteEncrypted ?? this.noteEncrypted,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (createdAtUtcMs.present) {
      map['created_at_utc_ms'] = Variable<int>(createdAtUtcMs.value);
    }
    if (substance.present) {
      map['substance'] = Variable<String>(substance.value);
    }
    if (intensityBefore.present) {
      map['intensity_before'] = Variable<int>(intensityBefore.value);
    }
    if (intensityAfter.present) {
      map['intensity_after'] = Variable<int>(intensityAfter.value);
    }
    if (haltFlagsJson.present) {
      map['halt_flags_json'] = Variable<String>(haltFlagsJson.value);
    }
    if (copingTool.present) {
      map['coping_tool'] = Variable<String>(copingTool.value);
    }
    if (surfSeconds.present) {
      map['surf_seconds'] = Variable<int>(surfSeconds.value);
    }
    if (noteEncrypted.present) {
      map['note_encrypted'] = Variable<String>(noteEncrypted.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CravingLogsCompanion(')
          ..write('id: $id, ')
          ..write('createdAtUtcMs: $createdAtUtcMs, ')
          ..write('substance: $substance, ')
          ..write('intensityBefore: $intensityBefore, ')
          ..write('intensityAfter: $intensityAfter, ')
          ..write('haltFlagsJson: $haltFlagsJson, ')
          ..write('copingTool: $copingTool, ')
          ..write('surfSeconds: $surfSeconds, ')
          ..write('noteEncrypted: $noteEncrypted, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CounterLapsesTable extends CounterLapses
    with TableInfo<$CounterLapsesTable, CounterLapseRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CounterLapsesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _counterIdMeta = const VerificationMeta(
    'counterId',
  );
  @override
  late final GeneratedColumn<String> counterId = GeneratedColumn<String>(
    'counter_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _labelMeta = const VerificationMeta('label');
  @override
  late final GeneratedColumn<String> label = GeneratedColumn<String>(
    'label',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _priorStartMsMeta = const VerificationMeta(
    'priorStartMs',
  );
  @override
  late final GeneratedColumn<int> priorStartMs = GeneratedColumn<int>(
    'prior_start_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lapseMsMeta = const VerificationMeta(
    'lapseMs',
  );
  @override
  late final GeneratedColumn<int> lapseMs = GeneratedColumn<int>(
    'lapse_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _priorDaysMeta = const VerificationMeta(
    'priorDays',
  );
  @override
  late final GeneratedColumn<int> priorDays = GeneratedColumn<int>(
    'prior_days',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _haltFlagsJsonMeta = const VerificationMeta(
    'haltFlagsJson',
  );
  @override
  late final GeneratedColumn<String> haltFlagsJson = GeneratedColumn<String>(
    'halt_flags_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _noteEncryptedMeta = const VerificationMeta(
    'noteEncrypted',
  );
  @override
  late final GeneratedColumn<String> noteEncrypted = GeneratedColumn<String>(
    'note_encrypted',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    counterId,
    label,
    priorStartMs,
    lapseMs,
    priorDays,
    haltFlagsJson,
    noteEncrypted,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'counter_lapses';
  @override
  VerificationContext validateIntegrity(
    Insertable<CounterLapseRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('counter_id')) {
      context.handle(
        _counterIdMeta,
        counterId.isAcceptableOrUnknown(data['counter_id']!, _counterIdMeta),
      );
    } else if (isInserting) {
      context.missing(_counterIdMeta);
    }
    if (data.containsKey('label')) {
      context.handle(
        _labelMeta,
        label.isAcceptableOrUnknown(data['label']!, _labelMeta),
      );
    } else if (isInserting) {
      context.missing(_labelMeta);
    }
    if (data.containsKey('prior_start_ms')) {
      context.handle(
        _priorStartMsMeta,
        priorStartMs.isAcceptableOrUnknown(
          data['prior_start_ms']!,
          _priorStartMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_priorStartMsMeta);
    }
    if (data.containsKey('lapse_ms')) {
      context.handle(
        _lapseMsMeta,
        lapseMs.isAcceptableOrUnknown(data['lapse_ms']!, _lapseMsMeta),
      );
    } else if (isInserting) {
      context.missing(_lapseMsMeta);
    }
    if (data.containsKey('prior_days')) {
      context.handle(
        _priorDaysMeta,
        priorDays.isAcceptableOrUnknown(data['prior_days']!, _priorDaysMeta),
      );
    } else if (isInserting) {
      context.missing(_priorDaysMeta);
    }
    if (data.containsKey('halt_flags_json')) {
      context.handle(
        _haltFlagsJsonMeta,
        haltFlagsJson.isAcceptableOrUnknown(
          data['halt_flags_json']!,
          _haltFlagsJsonMeta,
        ),
      );
    }
    if (data.containsKey('note_encrypted')) {
      context.handle(
        _noteEncryptedMeta,
        noteEncrypted.isAcceptableOrUnknown(
          data['note_encrypted']!,
          _noteEncryptedMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CounterLapseRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CounterLapseRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      counterId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}counter_id'],
      )!,
      label: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}label'],
      )!,
      priorStartMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}prior_start_ms'],
      )!,
      lapseMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}lapse_ms'],
      )!,
      priorDays: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}prior_days'],
      )!,
      haltFlagsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}halt_flags_json'],
      )!,
      noteEncrypted: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note_encrypted'],
      )!,
    );
  }

  @override
  $CounterLapsesTable createAlias(String alias) {
    return $CounterLapsesTable(attachedDatabase, alias);
  }
}

class CounterLapseRow extends DataClass implements Insertable<CounterLapseRow> {
  final String id;
  final String counterId;
  final String label;
  final int priorStartMs;
  final int lapseMs;
  final int priorDays;
  final String haltFlagsJson;
  final String noteEncrypted;
  const CounterLapseRow({
    required this.id,
    required this.counterId,
    required this.label,
    required this.priorStartMs,
    required this.lapseMs,
    required this.priorDays,
    required this.haltFlagsJson,
    required this.noteEncrypted,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['counter_id'] = Variable<String>(counterId);
    map['label'] = Variable<String>(label);
    map['prior_start_ms'] = Variable<int>(priorStartMs);
    map['lapse_ms'] = Variable<int>(lapseMs);
    map['prior_days'] = Variable<int>(priorDays);
    map['halt_flags_json'] = Variable<String>(haltFlagsJson);
    map['note_encrypted'] = Variable<String>(noteEncrypted);
    return map;
  }

  CounterLapsesCompanion toCompanion(bool nullToAbsent) {
    return CounterLapsesCompanion(
      id: Value(id),
      counterId: Value(counterId),
      label: Value(label),
      priorStartMs: Value(priorStartMs),
      lapseMs: Value(lapseMs),
      priorDays: Value(priorDays),
      haltFlagsJson: Value(haltFlagsJson),
      noteEncrypted: Value(noteEncrypted),
    );
  }

  factory CounterLapseRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CounterLapseRow(
      id: serializer.fromJson<String>(json['id']),
      counterId: serializer.fromJson<String>(json['counterId']),
      label: serializer.fromJson<String>(json['label']),
      priorStartMs: serializer.fromJson<int>(json['priorStartMs']),
      lapseMs: serializer.fromJson<int>(json['lapseMs']),
      priorDays: serializer.fromJson<int>(json['priorDays']),
      haltFlagsJson: serializer.fromJson<String>(json['haltFlagsJson']),
      noteEncrypted: serializer.fromJson<String>(json['noteEncrypted']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'counterId': serializer.toJson<String>(counterId),
      'label': serializer.toJson<String>(label),
      'priorStartMs': serializer.toJson<int>(priorStartMs),
      'lapseMs': serializer.toJson<int>(lapseMs),
      'priorDays': serializer.toJson<int>(priorDays),
      'haltFlagsJson': serializer.toJson<String>(haltFlagsJson),
      'noteEncrypted': serializer.toJson<String>(noteEncrypted),
    };
  }

  CounterLapseRow copyWith({
    String? id,
    String? counterId,
    String? label,
    int? priorStartMs,
    int? lapseMs,
    int? priorDays,
    String? haltFlagsJson,
    String? noteEncrypted,
  }) => CounterLapseRow(
    id: id ?? this.id,
    counterId: counterId ?? this.counterId,
    label: label ?? this.label,
    priorStartMs: priorStartMs ?? this.priorStartMs,
    lapseMs: lapseMs ?? this.lapseMs,
    priorDays: priorDays ?? this.priorDays,
    haltFlagsJson: haltFlagsJson ?? this.haltFlagsJson,
    noteEncrypted: noteEncrypted ?? this.noteEncrypted,
  );
  CounterLapseRow copyWithCompanion(CounterLapsesCompanion data) {
    return CounterLapseRow(
      id: data.id.present ? data.id.value : this.id,
      counterId: data.counterId.present ? data.counterId.value : this.counterId,
      label: data.label.present ? data.label.value : this.label,
      priorStartMs: data.priorStartMs.present
          ? data.priorStartMs.value
          : this.priorStartMs,
      lapseMs: data.lapseMs.present ? data.lapseMs.value : this.lapseMs,
      priorDays: data.priorDays.present ? data.priorDays.value : this.priorDays,
      haltFlagsJson: data.haltFlagsJson.present
          ? data.haltFlagsJson.value
          : this.haltFlagsJson,
      noteEncrypted: data.noteEncrypted.present
          ? data.noteEncrypted.value
          : this.noteEncrypted,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CounterLapseRow(')
          ..write('id: $id, ')
          ..write('counterId: $counterId, ')
          ..write('label: $label, ')
          ..write('priorStartMs: $priorStartMs, ')
          ..write('lapseMs: $lapseMs, ')
          ..write('priorDays: $priorDays, ')
          ..write('haltFlagsJson: $haltFlagsJson, ')
          ..write('noteEncrypted: $noteEncrypted')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    counterId,
    label,
    priorStartMs,
    lapseMs,
    priorDays,
    haltFlagsJson,
    noteEncrypted,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CounterLapseRow &&
          other.id == this.id &&
          other.counterId == this.counterId &&
          other.label == this.label &&
          other.priorStartMs == this.priorStartMs &&
          other.lapseMs == this.lapseMs &&
          other.priorDays == this.priorDays &&
          other.haltFlagsJson == this.haltFlagsJson &&
          other.noteEncrypted == this.noteEncrypted);
}

class CounterLapsesCompanion extends UpdateCompanion<CounterLapseRow> {
  final Value<String> id;
  final Value<String> counterId;
  final Value<String> label;
  final Value<int> priorStartMs;
  final Value<int> lapseMs;
  final Value<int> priorDays;
  final Value<String> haltFlagsJson;
  final Value<String> noteEncrypted;
  final Value<int> rowid;
  const CounterLapsesCompanion({
    this.id = const Value.absent(),
    this.counterId = const Value.absent(),
    this.label = const Value.absent(),
    this.priorStartMs = const Value.absent(),
    this.lapseMs = const Value.absent(),
    this.priorDays = const Value.absent(),
    this.haltFlagsJson = const Value.absent(),
    this.noteEncrypted = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CounterLapsesCompanion.insert({
    required String id,
    required String counterId,
    required String label,
    required int priorStartMs,
    required int lapseMs,
    required int priorDays,
    this.haltFlagsJson = const Value.absent(),
    this.noteEncrypted = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       counterId = Value(counterId),
       label = Value(label),
       priorStartMs = Value(priorStartMs),
       lapseMs = Value(lapseMs),
       priorDays = Value(priorDays);
  static Insertable<CounterLapseRow> custom({
    Expression<String>? id,
    Expression<String>? counterId,
    Expression<String>? label,
    Expression<int>? priorStartMs,
    Expression<int>? lapseMs,
    Expression<int>? priorDays,
    Expression<String>? haltFlagsJson,
    Expression<String>? noteEncrypted,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (counterId != null) 'counter_id': counterId,
      if (label != null) 'label': label,
      if (priorStartMs != null) 'prior_start_ms': priorStartMs,
      if (lapseMs != null) 'lapse_ms': lapseMs,
      if (priorDays != null) 'prior_days': priorDays,
      if (haltFlagsJson != null) 'halt_flags_json': haltFlagsJson,
      if (noteEncrypted != null) 'note_encrypted': noteEncrypted,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CounterLapsesCompanion copyWith({
    Value<String>? id,
    Value<String>? counterId,
    Value<String>? label,
    Value<int>? priorStartMs,
    Value<int>? lapseMs,
    Value<int>? priorDays,
    Value<String>? haltFlagsJson,
    Value<String>? noteEncrypted,
    Value<int>? rowid,
  }) {
    return CounterLapsesCompanion(
      id: id ?? this.id,
      counterId: counterId ?? this.counterId,
      label: label ?? this.label,
      priorStartMs: priorStartMs ?? this.priorStartMs,
      lapseMs: lapseMs ?? this.lapseMs,
      priorDays: priorDays ?? this.priorDays,
      haltFlagsJson: haltFlagsJson ?? this.haltFlagsJson,
      noteEncrypted: noteEncrypted ?? this.noteEncrypted,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (counterId.present) {
      map['counter_id'] = Variable<String>(counterId.value);
    }
    if (label.present) {
      map['label'] = Variable<String>(label.value);
    }
    if (priorStartMs.present) {
      map['prior_start_ms'] = Variable<int>(priorStartMs.value);
    }
    if (lapseMs.present) {
      map['lapse_ms'] = Variable<int>(lapseMs.value);
    }
    if (priorDays.present) {
      map['prior_days'] = Variable<int>(priorDays.value);
    }
    if (haltFlagsJson.present) {
      map['halt_flags_json'] = Variable<String>(haltFlagsJson.value);
    }
    if (noteEncrypted.present) {
      map['note_encrypted'] = Variable<String>(noteEncrypted.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CounterLapsesCompanion(')
          ..write('id: $id, ')
          ..write('counterId: $counterId, ')
          ..write('label: $label, ')
          ..write('priorStartMs: $priorStartMs, ')
          ..write('lapseMs: $lapseMs, ')
          ..write('priorDays: $priorDays, ')
          ..write('haltFlagsJson: $haltFlagsJson, ')
          ..write('noteEncrypted: $noteEncrypted, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $EncryptedWorksheetsTable extends EncryptedWorksheets
    with TableInfo<$EncryptedWorksheetsTable, EncryptedWorksheetRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EncryptedWorksheetsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
  static const VerificationMeta _completedMeta = const VerificationMeta(
    'completed',
  );
  @override
  late final GeneratedColumn<bool> completed = GeneratedColumn<bool>(
    'completed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("completed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadEncryptedMeta = const VerificationMeta(
    'payloadEncrypted',
  );
  @override
  late final GeneratedColumn<String> payloadEncrypted = GeneratedColumn<String>(
    'payload_encrypted',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _signOffJsonMeta = const VerificationMeta(
    'signOffJson',
  );
  @override
  late final GeneratedColumn<String> signOffJson = GeneratedColumn<String>(
    'sign_off_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    category,
    completed,
    updatedAtMs,
    payloadEncrypted,
    signOffJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'encrypted_worksheets';
  @override
  VerificationContext validateIntegrity(
    Insertable<EncryptedWorksheetRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('completed')) {
      context.handle(
        _completedMeta,
        completed.isAcceptableOrUnknown(data['completed']!, _completedMeta),
      );
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    if (data.containsKey('payload_encrypted')) {
      context.handle(
        _payloadEncryptedMeta,
        payloadEncrypted.isAcceptableOrUnknown(
          data['payload_encrypted']!,
          _payloadEncryptedMeta,
        ),
      );
    }
    if (data.containsKey('sign_off_json')) {
      context.handle(
        _signOffJsonMeta,
        signOffJson.isAcceptableOrUnknown(
          data['sign_off_json']!,
          _signOffJsonMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  EncryptedWorksheetRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return EncryptedWorksheetRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      completed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}completed'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
      payloadEncrypted: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_encrypted'],
      )!,
      signOffJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sign_off_json'],
      ),
    );
  }

  @override
  $EncryptedWorksheetsTable createAlias(String alias) {
    return $EncryptedWorksheetsTable(attachedDatabase, alias);
  }
}

class EncryptedWorksheetRow extends DataClass
    implements Insertable<EncryptedWorksheetRow> {
  final String id;
  final String category;
  final bool completed;
  final int updatedAtMs;
  final String payloadEncrypted;
  final String? signOffJson;
  const EncryptedWorksheetRow({
    required this.id,
    required this.category,
    required this.completed,
    required this.updatedAtMs,
    required this.payloadEncrypted,
    this.signOffJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['category'] = Variable<String>(category);
    map['completed'] = Variable<bool>(completed);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    map['payload_encrypted'] = Variable<String>(payloadEncrypted);
    if (!nullToAbsent || signOffJson != null) {
      map['sign_off_json'] = Variable<String>(signOffJson);
    }
    return map;
  }

  EncryptedWorksheetsCompanion toCompanion(bool nullToAbsent) {
    return EncryptedWorksheetsCompanion(
      id: Value(id),
      category: Value(category),
      completed: Value(completed),
      updatedAtMs: Value(updatedAtMs),
      payloadEncrypted: Value(payloadEncrypted),
      signOffJson: signOffJson == null && nullToAbsent
          ? const Value.absent()
          : Value(signOffJson),
    );
  }

  factory EncryptedWorksheetRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return EncryptedWorksheetRow(
      id: serializer.fromJson<String>(json['id']),
      category: serializer.fromJson<String>(json['category']),
      completed: serializer.fromJson<bool>(json['completed']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
      payloadEncrypted: serializer.fromJson<String>(json['payloadEncrypted']),
      signOffJson: serializer.fromJson<String?>(json['signOffJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'category': serializer.toJson<String>(category),
      'completed': serializer.toJson<bool>(completed),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
      'payloadEncrypted': serializer.toJson<String>(payloadEncrypted),
      'signOffJson': serializer.toJson<String?>(signOffJson),
    };
  }

  EncryptedWorksheetRow copyWith({
    String? id,
    String? category,
    bool? completed,
    int? updatedAtMs,
    String? payloadEncrypted,
    Value<String?> signOffJson = const Value.absent(),
  }) => EncryptedWorksheetRow(
    id: id ?? this.id,
    category: category ?? this.category,
    completed: completed ?? this.completed,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    payloadEncrypted: payloadEncrypted ?? this.payloadEncrypted,
    signOffJson: signOffJson.present ? signOffJson.value : this.signOffJson,
  );
  EncryptedWorksheetRow copyWithCompanion(EncryptedWorksheetsCompanion data) {
    return EncryptedWorksheetRow(
      id: data.id.present ? data.id.value : this.id,
      category: data.category.present ? data.category.value : this.category,
      completed: data.completed.present ? data.completed.value : this.completed,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
      payloadEncrypted: data.payloadEncrypted.present
          ? data.payloadEncrypted.value
          : this.payloadEncrypted,
      signOffJson: data.signOffJson.present
          ? data.signOffJson.value
          : this.signOffJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('EncryptedWorksheetRow(')
          ..write('id: $id, ')
          ..write('category: $category, ')
          ..write('completed: $completed, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('payloadEncrypted: $payloadEncrypted, ')
          ..write('signOffJson: $signOffJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    category,
    completed,
    updatedAtMs,
    payloadEncrypted,
    signOffJson,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is EncryptedWorksheetRow &&
          other.id == this.id &&
          other.category == this.category &&
          other.completed == this.completed &&
          other.updatedAtMs == this.updatedAtMs &&
          other.payloadEncrypted == this.payloadEncrypted &&
          other.signOffJson == this.signOffJson);
}

class EncryptedWorksheetsCompanion
    extends UpdateCompanion<EncryptedWorksheetRow> {
  final Value<String> id;
  final Value<String> category;
  final Value<bool> completed;
  final Value<int> updatedAtMs;
  final Value<String> payloadEncrypted;
  final Value<String?> signOffJson;
  final Value<int> rowid;
  const EncryptedWorksheetsCompanion({
    this.id = const Value.absent(),
    this.category = const Value.absent(),
    this.completed = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.payloadEncrypted = const Value.absent(),
    this.signOffJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  EncryptedWorksheetsCompanion.insert({
    required String id,
    required String category,
    this.completed = const Value.absent(),
    required int updatedAtMs,
    this.payloadEncrypted = const Value.absent(),
    this.signOffJson = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       category = Value(category),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<EncryptedWorksheetRow> custom({
    Expression<String>? id,
    Expression<String>? category,
    Expression<bool>? completed,
    Expression<int>? updatedAtMs,
    Expression<String>? payloadEncrypted,
    Expression<String>? signOffJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (category != null) 'category': category,
      if (completed != null) 'completed': completed,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (payloadEncrypted != null) 'payload_encrypted': payloadEncrypted,
      if (signOffJson != null) 'sign_off_json': signOffJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  EncryptedWorksheetsCompanion copyWith({
    Value<String>? id,
    Value<String>? category,
    Value<bool>? completed,
    Value<int>? updatedAtMs,
    Value<String>? payloadEncrypted,
    Value<String?>? signOffJson,
    Value<int>? rowid,
  }) {
    return EncryptedWorksheetsCompanion(
      id: id ?? this.id,
      category: category ?? this.category,
      completed: completed ?? this.completed,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      payloadEncrypted: payloadEncrypted ?? this.payloadEncrypted,
      signOffJson: signOffJson ?? this.signOffJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (completed.present) {
      map['completed'] = Variable<bool>(completed.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (payloadEncrypted.present) {
      map['payload_encrypted'] = Variable<String>(payloadEncrypted.value);
    }
    if (signOffJson.present) {
      map['sign_off_json'] = Variable<String>(signOffJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EncryptedWorksheetsCompanion(')
          ..write('id: $id, ')
          ..write('category: $category, ')
          ..write('completed: $completed, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('payloadEncrypted: $payloadEncrypted, ')
          ..write('signOffJson: $signOffJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MetaprogressionStatesTable extends MetaprogressionStates
    with TableInfo<$MetaprogressionStatesTable, MetaprogressionStateRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MetaprogressionStatesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _unlockedRelicsJsonMeta =
      const VerificationMeta('unlockedRelicsJson');
  @override
  late final GeneratedColumn<String> unlockedRelicsJson =
      GeneratedColumn<String>(
        'unlocked_relics_json',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('[]'),
      );
  static const VerificationMeta _activeLoadoutJsonMeta = const VerificationMeta(
    'activeLoadoutJson',
  );
  @override
  late final GeneratedColumn<String> activeLoadoutJson =
      GeneratedColumn<String>(
        'active_loadout_json',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('[]'),
      );
  static const VerificationMeta _questStatesJsonMeta = const VerificationMeta(
    'questStatesJson',
  );
  @override
  late final GeneratedColumn<String> questStatesJson = GeneratedColumn<String>(
    'quest_states_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  static const VerificationMeta _weeklyArcJsonMeta = const VerificationMeta(
    'weeklyArcJson',
  );
  @override
  late final GeneratedColumn<String> weeklyArcJson = GeneratedColumn<String>(
    'weekly_arc_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  static const VerificationMeta _statsJsonMeta = const VerificationMeta(
    'statsJson',
  );
  @override
  late final GeneratedColumn<String> statsJson = GeneratedColumn<String>(
    'stats_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    unlockedRelicsJson,
    activeLoadoutJson,
    questStatesJson,
    weeklyArcJson,
    statsJson,
    updatedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'metaprogression_states';
  @override
  VerificationContext validateIntegrity(
    Insertable<MetaprogressionStateRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('unlocked_relics_json')) {
      context.handle(
        _unlockedRelicsJsonMeta,
        unlockedRelicsJson.isAcceptableOrUnknown(
          data['unlocked_relics_json']!,
          _unlockedRelicsJsonMeta,
        ),
      );
    }
    if (data.containsKey('active_loadout_json')) {
      context.handle(
        _activeLoadoutJsonMeta,
        activeLoadoutJson.isAcceptableOrUnknown(
          data['active_loadout_json']!,
          _activeLoadoutJsonMeta,
        ),
      );
    }
    if (data.containsKey('quest_states_json')) {
      context.handle(
        _questStatesJsonMeta,
        questStatesJson.isAcceptableOrUnknown(
          data['quest_states_json']!,
          _questStatesJsonMeta,
        ),
      );
    }
    if (data.containsKey('weekly_arc_json')) {
      context.handle(
        _weeklyArcJsonMeta,
        weeklyArcJson.isAcceptableOrUnknown(
          data['weekly_arc_json']!,
          _weeklyArcJsonMeta,
        ),
      );
    }
    if (data.containsKey('stats_json')) {
      context.handle(
        _statsJsonMeta,
        statsJson.isAcceptableOrUnknown(data['stats_json']!, _statsJsonMeta),
      );
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MetaprogressionStateRow map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MetaprogressionStateRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      unlockedRelicsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}unlocked_relics_json'],
      )!,
      activeLoadoutJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}active_loadout_json'],
      )!,
      questStatesJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}quest_states_json'],
      )!,
      weeklyArcJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}weekly_arc_json'],
      )!,
      statsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}stats_json'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
    );
  }

  @override
  $MetaprogressionStatesTable createAlias(String alias) {
    return $MetaprogressionStatesTable(attachedDatabase, alias);
  }
}

class MetaprogressionStateRow extends DataClass
    implements Insertable<MetaprogressionStateRow> {
  final String id;
  final String unlockedRelicsJson;
  final String activeLoadoutJson;
  final String questStatesJson;
  final String weeklyArcJson;
  final String statsJson;
  final int updatedAtMs;
  const MetaprogressionStateRow({
    required this.id,
    required this.unlockedRelicsJson,
    required this.activeLoadoutJson,
    required this.questStatesJson,
    required this.weeklyArcJson,
    required this.statsJson,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['unlocked_relics_json'] = Variable<String>(unlockedRelicsJson);
    map['active_loadout_json'] = Variable<String>(activeLoadoutJson);
    map['quest_states_json'] = Variable<String>(questStatesJson);
    map['weekly_arc_json'] = Variable<String>(weeklyArcJson);
    map['stats_json'] = Variable<String>(statsJson);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  MetaprogressionStatesCompanion toCompanion(bool nullToAbsent) {
    return MetaprogressionStatesCompanion(
      id: Value(id),
      unlockedRelicsJson: Value(unlockedRelicsJson),
      activeLoadoutJson: Value(activeLoadoutJson),
      questStatesJson: Value(questStatesJson),
      weeklyArcJson: Value(weeklyArcJson),
      statsJson: Value(statsJson),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory MetaprogressionStateRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MetaprogressionStateRow(
      id: serializer.fromJson<String>(json['id']),
      unlockedRelicsJson: serializer.fromJson<String>(
        json['unlockedRelicsJson'],
      ),
      activeLoadoutJson: serializer.fromJson<String>(json['activeLoadoutJson']),
      questStatesJson: serializer.fromJson<String>(json['questStatesJson']),
      weeklyArcJson: serializer.fromJson<String>(json['weeklyArcJson']),
      statsJson: serializer.fromJson<String>(json['statsJson']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'unlockedRelicsJson': serializer.toJson<String>(unlockedRelicsJson),
      'activeLoadoutJson': serializer.toJson<String>(activeLoadoutJson),
      'questStatesJson': serializer.toJson<String>(questStatesJson),
      'weeklyArcJson': serializer.toJson<String>(weeklyArcJson),
      'statsJson': serializer.toJson<String>(statsJson),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  MetaprogressionStateRow copyWith({
    String? id,
    String? unlockedRelicsJson,
    String? activeLoadoutJson,
    String? questStatesJson,
    String? weeklyArcJson,
    String? statsJson,
    int? updatedAtMs,
  }) => MetaprogressionStateRow(
    id: id ?? this.id,
    unlockedRelicsJson: unlockedRelicsJson ?? this.unlockedRelicsJson,
    activeLoadoutJson: activeLoadoutJson ?? this.activeLoadoutJson,
    questStatesJson: questStatesJson ?? this.questStatesJson,
    weeklyArcJson: weeklyArcJson ?? this.weeklyArcJson,
    statsJson: statsJson ?? this.statsJson,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );
  MetaprogressionStateRow copyWithCompanion(
    MetaprogressionStatesCompanion data,
  ) {
    return MetaprogressionStateRow(
      id: data.id.present ? data.id.value : this.id,
      unlockedRelicsJson: data.unlockedRelicsJson.present
          ? data.unlockedRelicsJson.value
          : this.unlockedRelicsJson,
      activeLoadoutJson: data.activeLoadoutJson.present
          ? data.activeLoadoutJson.value
          : this.activeLoadoutJson,
      questStatesJson: data.questStatesJson.present
          ? data.questStatesJson.value
          : this.questStatesJson,
      weeklyArcJson: data.weeklyArcJson.present
          ? data.weeklyArcJson.value
          : this.weeklyArcJson,
      statsJson: data.statsJson.present ? data.statsJson.value : this.statsJson,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MetaprogressionStateRow(')
          ..write('id: $id, ')
          ..write('unlockedRelicsJson: $unlockedRelicsJson, ')
          ..write('activeLoadoutJson: $activeLoadoutJson, ')
          ..write('questStatesJson: $questStatesJson, ')
          ..write('weeklyArcJson: $weeklyArcJson, ')
          ..write('statsJson: $statsJson, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    unlockedRelicsJson,
    activeLoadoutJson,
    questStatesJson,
    weeklyArcJson,
    statsJson,
    updatedAtMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MetaprogressionStateRow &&
          other.id == this.id &&
          other.unlockedRelicsJson == this.unlockedRelicsJson &&
          other.activeLoadoutJson == this.activeLoadoutJson &&
          other.questStatesJson == this.questStatesJson &&
          other.weeklyArcJson == this.weeklyArcJson &&
          other.statsJson == this.statsJson &&
          other.updatedAtMs == this.updatedAtMs);
}

class MetaprogressionStatesCompanion
    extends UpdateCompanion<MetaprogressionStateRow> {
  final Value<String> id;
  final Value<String> unlockedRelicsJson;
  final Value<String> activeLoadoutJson;
  final Value<String> questStatesJson;
  final Value<String> weeklyArcJson;
  final Value<String> statsJson;
  final Value<int> updatedAtMs;
  final Value<int> rowid;
  const MetaprogressionStatesCompanion({
    this.id = const Value.absent(),
    this.unlockedRelicsJson = const Value.absent(),
    this.activeLoadoutJson = const Value.absent(),
    this.questStatesJson = const Value.absent(),
    this.weeklyArcJson = const Value.absent(),
    this.statsJson = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MetaprogressionStatesCompanion.insert({
    required String id,
    this.unlockedRelicsJson = const Value.absent(),
    this.activeLoadoutJson = const Value.absent(),
    this.questStatesJson = const Value.absent(),
    this.weeklyArcJson = const Value.absent(),
    this.statsJson = const Value.absent(),
    required int updatedAtMs,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<MetaprogressionStateRow> custom({
    Expression<String>? id,
    Expression<String>? unlockedRelicsJson,
    Expression<String>? activeLoadoutJson,
    Expression<String>? questStatesJson,
    Expression<String>? weeklyArcJson,
    Expression<String>? statsJson,
    Expression<int>? updatedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (unlockedRelicsJson != null)
        'unlocked_relics_json': unlockedRelicsJson,
      if (activeLoadoutJson != null) 'active_loadout_json': activeLoadoutJson,
      if (questStatesJson != null) 'quest_states_json': questStatesJson,
      if (weeklyArcJson != null) 'weekly_arc_json': weeklyArcJson,
      if (statsJson != null) 'stats_json': statsJson,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MetaprogressionStatesCompanion copyWith({
    Value<String>? id,
    Value<String>? unlockedRelicsJson,
    Value<String>? activeLoadoutJson,
    Value<String>? questStatesJson,
    Value<String>? weeklyArcJson,
    Value<String>? statsJson,
    Value<int>? updatedAtMs,
    Value<int>? rowid,
  }) {
    return MetaprogressionStatesCompanion(
      id: id ?? this.id,
      unlockedRelicsJson: unlockedRelicsJson ?? this.unlockedRelicsJson,
      activeLoadoutJson: activeLoadoutJson ?? this.activeLoadoutJson,
      questStatesJson: questStatesJson ?? this.questStatesJson,
      weeklyArcJson: weeklyArcJson ?? this.weeklyArcJson,
      statsJson: statsJson ?? this.statsJson,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (unlockedRelicsJson.present) {
      map['unlocked_relics_json'] = Variable<String>(unlockedRelicsJson.value);
    }
    if (activeLoadoutJson.present) {
      map['active_loadout_json'] = Variable<String>(activeLoadoutJson.value);
    }
    if (questStatesJson.present) {
      map['quest_states_json'] = Variable<String>(questStatesJson.value);
    }
    if (weeklyArcJson.present) {
      map['weekly_arc_json'] = Variable<String>(weeklyArcJson.value);
    }
    if (statsJson.present) {
      map['stats_json'] = Variable<String>(statsJson.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MetaprogressionStatesCompanion(')
          ..write('id: $id, ')
          ..write('unlockedRelicsJson: $unlockedRelicsJson, ')
          ..write('activeLoadoutJson: $activeLoadoutJson, ')
          ..write('questStatesJson: $questStatesJson, ')
          ..write('weeklyArcJson: $weeklyArcJson, ')
          ..write('statsJson: $statsJson, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncOutboxEntriesTable extends SyncOutboxEntries
    with TableInfo<$SyncOutboxEntriesTable, SyncOutboxEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncOutboxEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ownerKeyHashMeta = const VerificationMeta(
    'ownerKeyHash',
  );
  @override
  late final GeneratedColumn<String> ownerKeyHash = GeneratedColumn<String>(
    'owner_key_hash',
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
  static const VerificationMeta _deltaEncryptedMeta = const VerificationMeta(
    'deltaEncrypted',
  );
  @override
  late final GeneratedColumn<String> deltaEncrypted = GeneratedColumn<String>(
    'delta_encrypted',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sequenceMeta = const VerificationMeta(
    'sequence',
  );
  @override
  late final GeneratedColumn<int> sequence = GeneratedColumn<int>(
    'sequence',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _syncedMeta = const VerificationMeta('synced');
  @override
  late final GeneratedColumn<bool> synced = GeneratedColumn<bool>(
    'synced',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("synced" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    ownerKeyHash,
    entityType,
    entityId,
    deltaEncrypted,
    sequence,
    createdAtMs,
    synced,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_outbox_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncOutboxEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('owner_key_hash')) {
      context.handle(
        _ownerKeyHashMeta,
        ownerKeyHash.isAcceptableOrUnknown(
          data['owner_key_hash']!,
          _ownerKeyHashMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_ownerKeyHashMeta);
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
    if (data.containsKey('delta_encrypted')) {
      context.handle(
        _deltaEncryptedMeta,
        deltaEncrypted.isAcceptableOrUnknown(
          data['delta_encrypted']!,
          _deltaEncryptedMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_deltaEncryptedMeta);
    }
    if (data.containsKey('sequence')) {
      context.handle(
        _sequenceMeta,
        sequence.isAcceptableOrUnknown(data['sequence']!, _sequenceMeta),
      );
    } else if (isInserting) {
      context.missing(_sequenceMeta);
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    if (data.containsKey('synced')) {
      context.handle(
        _syncedMeta,
        synced.isAcceptableOrUnknown(data['synced']!, _syncedMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SyncOutboxEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncOutboxEntry(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      ownerKeyHash: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_key_hash'],
      )!,
      entityType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_type'],
      )!,
      entityId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_id'],
      )!,
      deltaEncrypted: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}delta_encrypted'],
      )!,
      sequence: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sequence'],
      )!,
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
      synced: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}synced'],
      )!,
    );
  }

  @override
  $SyncOutboxEntriesTable createAlias(String alias) {
    return $SyncOutboxEntriesTable(attachedDatabase, alias);
  }
}

class SyncOutboxEntry extends DataClass implements Insertable<SyncOutboxEntry> {
  final String id;
  final String ownerKeyHash;
  final String entityType;
  final String entityId;
  final String deltaEncrypted;
  final int sequence;
  final int createdAtMs;
  final bool synced;
  const SyncOutboxEntry({
    required this.id,
    required this.ownerKeyHash,
    required this.entityType,
    required this.entityId,
    required this.deltaEncrypted,
    required this.sequence,
    required this.createdAtMs,
    required this.synced,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['owner_key_hash'] = Variable<String>(ownerKeyHash);
    map['entity_type'] = Variable<String>(entityType);
    map['entity_id'] = Variable<String>(entityId);
    map['delta_encrypted'] = Variable<String>(deltaEncrypted);
    map['sequence'] = Variable<int>(sequence);
    map['created_at_ms'] = Variable<int>(createdAtMs);
    map['synced'] = Variable<bool>(synced);
    return map;
  }

  SyncOutboxEntriesCompanion toCompanion(bool nullToAbsent) {
    return SyncOutboxEntriesCompanion(
      id: Value(id),
      ownerKeyHash: Value(ownerKeyHash),
      entityType: Value(entityType),
      entityId: Value(entityId),
      deltaEncrypted: Value(deltaEncrypted),
      sequence: Value(sequence),
      createdAtMs: Value(createdAtMs),
      synced: Value(synced),
    );
  }

  factory SyncOutboxEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncOutboxEntry(
      id: serializer.fromJson<String>(json['id']),
      ownerKeyHash: serializer.fromJson<String>(json['ownerKeyHash']),
      entityType: serializer.fromJson<String>(json['entityType']),
      entityId: serializer.fromJson<String>(json['entityId']),
      deltaEncrypted: serializer.fromJson<String>(json['deltaEncrypted']),
      sequence: serializer.fromJson<int>(json['sequence']),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
      synced: serializer.fromJson<bool>(json['synced']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'ownerKeyHash': serializer.toJson<String>(ownerKeyHash),
      'entityType': serializer.toJson<String>(entityType),
      'entityId': serializer.toJson<String>(entityId),
      'deltaEncrypted': serializer.toJson<String>(deltaEncrypted),
      'sequence': serializer.toJson<int>(sequence),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
      'synced': serializer.toJson<bool>(synced),
    };
  }

  SyncOutboxEntry copyWith({
    String? id,
    String? ownerKeyHash,
    String? entityType,
    String? entityId,
    String? deltaEncrypted,
    int? sequence,
    int? createdAtMs,
    bool? synced,
  }) => SyncOutboxEntry(
    id: id ?? this.id,
    ownerKeyHash: ownerKeyHash ?? this.ownerKeyHash,
    entityType: entityType ?? this.entityType,
    entityId: entityId ?? this.entityId,
    deltaEncrypted: deltaEncrypted ?? this.deltaEncrypted,
    sequence: sequence ?? this.sequence,
    createdAtMs: createdAtMs ?? this.createdAtMs,
    synced: synced ?? this.synced,
  );
  SyncOutboxEntry copyWithCompanion(SyncOutboxEntriesCompanion data) {
    return SyncOutboxEntry(
      id: data.id.present ? data.id.value : this.id,
      ownerKeyHash: data.ownerKeyHash.present
          ? data.ownerKeyHash.value
          : this.ownerKeyHash,
      entityType: data.entityType.present
          ? data.entityType.value
          : this.entityType,
      entityId: data.entityId.present ? data.entityId.value : this.entityId,
      deltaEncrypted: data.deltaEncrypted.present
          ? data.deltaEncrypted.value
          : this.deltaEncrypted,
      sequence: data.sequence.present ? data.sequence.value : this.sequence,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
      synced: data.synced.present ? data.synced.value : this.synced,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncOutboxEntry(')
          ..write('id: $id, ')
          ..write('ownerKeyHash: $ownerKeyHash, ')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId, ')
          ..write('deltaEncrypted: $deltaEncrypted, ')
          ..write('sequence: $sequence, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('synced: $synced')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    ownerKeyHash,
    entityType,
    entityId,
    deltaEncrypted,
    sequence,
    createdAtMs,
    synced,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncOutboxEntry &&
          other.id == this.id &&
          other.ownerKeyHash == this.ownerKeyHash &&
          other.entityType == this.entityType &&
          other.entityId == this.entityId &&
          other.deltaEncrypted == this.deltaEncrypted &&
          other.sequence == this.sequence &&
          other.createdAtMs == this.createdAtMs &&
          other.synced == this.synced);
}

class SyncOutboxEntriesCompanion extends UpdateCompanion<SyncOutboxEntry> {
  final Value<String> id;
  final Value<String> ownerKeyHash;
  final Value<String> entityType;
  final Value<String> entityId;
  final Value<String> deltaEncrypted;
  final Value<int> sequence;
  final Value<int> createdAtMs;
  final Value<bool> synced;
  final Value<int> rowid;
  const SyncOutboxEntriesCompanion({
    this.id = const Value.absent(),
    this.ownerKeyHash = const Value.absent(),
    this.entityType = const Value.absent(),
    this.entityId = const Value.absent(),
    this.deltaEncrypted = const Value.absent(),
    this.sequence = const Value.absent(),
    this.createdAtMs = const Value.absent(),
    this.synced = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncOutboxEntriesCompanion.insert({
    required String id,
    required String ownerKeyHash,
    required String entityType,
    required String entityId,
    required String deltaEncrypted,
    required int sequence,
    required int createdAtMs,
    this.synced = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       ownerKeyHash = Value(ownerKeyHash),
       entityType = Value(entityType),
       entityId = Value(entityId),
       deltaEncrypted = Value(deltaEncrypted),
       sequence = Value(sequence),
       createdAtMs = Value(createdAtMs);
  static Insertable<SyncOutboxEntry> custom({
    Expression<String>? id,
    Expression<String>? ownerKeyHash,
    Expression<String>? entityType,
    Expression<String>? entityId,
    Expression<String>? deltaEncrypted,
    Expression<int>? sequence,
    Expression<int>? createdAtMs,
    Expression<bool>? synced,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (ownerKeyHash != null) 'owner_key_hash': ownerKeyHash,
      if (entityType != null) 'entity_type': entityType,
      if (entityId != null) 'entity_id': entityId,
      if (deltaEncrypted != null) 'delta_encrypted': deltaEncrypted,
      if (sequence != null) 'sequence': sequence,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (synced != null) 'synced': synced,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncOutboxEntriesCompanion copyWith({
    Value<String>? id,
    Value<String>? ownerKeyHash,
    Value<String>? entityType,
    Value<String>? entityId,
    Value<String>? deltaEncrypted,
    Value<int>? sequence,
    Value<int>? createdAtMs,
    Value<bool>? synced,
    Value<int>? rowid,
  }) {
    return SyncOutboxEntriesCompanion(
      id: id ?? this.id,
      ownerKeyHash: ownerKeyHash ?? this.ownerKeyHash,
      entityType: entityType ?? this.entityType,
      entityId: entityId ?? this.entityId,
      deltaEncrypted: deltaEncrypted ?? this.deltaEncrypted,
      sequence: sequence ?? this.sequence,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      synced: synced ?? this.synced,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (ownerKeyHash.present) {
      map['owner_key_hash'] = Variable<String>(ownerKeyHash.value);
    }
    if (entityType.present) {
      map['entity_type'] = Variable<String>(entityType.value);
    }
    if (entityId.present) {
      map['entity_id'] = Variable<String>(entityId.value);
    }
    if (deltaEncrypted.present) {
      map['delta_encrypted'] = Variable<String>(deltaEncrypted.value);
    }
    if (sequence.present) {
      map['sequence'] = Variable<int>(sequence.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    if (synced.present) {
      map['synced'] = Variable<bool>(synced.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncOutboxEntriesCompanion(')
          ..write('id: $id, ')
          ..write('ownerKeyHash: $ownerKeyHash, ')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId, ')
          ..write('deltaEncrypted: $deltaEncrypted, ')
          ..write('sequence: $sequence, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('synced: $synced, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SupportTicketsTable extends SupportTickets
    with TableInfo<$SupportTicketsTable, SupportTicket> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SupportTicketsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _noteEncryptedMeta = const VerificationMeta(
    'noteEncrypted',
  );
  @override
  late final GeneratedColumn<String> noteEncrypted = GeneratedColumn<String>(
    'note_encrypted',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _reopenCountMeta = const VerificationMeta(
    'reopenCount',
  );
  @override
  late final GeneratedColumn<int> reopenCount = GeneratedColumn<int>(
    'reopen_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    category,
    status,
    noteEncrypted,
    createdAtMs,
    updatedAtMs,
    reopenCount,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'support_tickets';
  @override
  VerificationContext validateIntegrity(
    Insertable<SupportTicket> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('note_encrypted')) {
      context.handle(
        _noteEncryptedMeta,
        noteEncrypted.isAcceptableOrUnknown(
          data['note_encrypted']!,
          _noteEncryptedMeta,
        ),
      );
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    if (data.containsKey('reopen_count')) {
      context.handle(
        _reopenCountMeta,
        reopenCount.isAcceptableOrUnknown(
          data['reopen_count']!,
          _reopenCountMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SupportTicket map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SupportTicket(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      noteEncrypted: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note_encrypted'],
      )!,
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
      reopenCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}reopen_count'],
      )!,
    );
  }

  @override
  $SupportTicketsTable createAlias(String alias) {
    return $SupportTicketsTable(attachedDatabase, alias);
  }
}

class SupportTicket extends DataClass implements Insertable<SupportTicket> {
  final String id;
  final String category;
  final String status;
  final String noteEncrypted;
  final int createdAtMs;
  final int updatedAtMs;
  final int reopenCount;
  const SupportTicket({
    required this.id,
    required this.category,
    required this.status,
    required this.noteEncrypted,
    required this.createdAtMs,
    required this.updatedAtMs,
    required this.reopenCount,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['category'] = Variable<String>(category);
    map['status'] = Variable<String>(status);
    map['note_encrypted'] = Variable<String>(noteEncrypted);
    map['created_at_ms'] = Variable<int>(createdAtMs);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    map['reopen_count'] = Variable<int>(reopenCount);
    return map;
  }

  SupportTicketsCompanion toCompanion(bool nullToAbsent) {
    return SupportTicketsCompanion(
      id: Value(id),
      category: Value(category),
      status: Value(status),
      noteEncrypted: Value(noteEncrypted),
      createdAtMs: Value(createdAtMs),
      updatedAtMs: Value(updatedAtMs),
      reopenCount: Value(reopenCount),
    );
  }

  factory SupportTicket.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SupportTicket(
      id: serializer.fromJson<String>(json['id']),
      category: serializer.fromJson<String>(json['category']),
      status: serializer.fromJson<String>(json['status']),
      noteEncrypted: serializer.fromJson<String>(json['noteEncrypted']),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
      reopenCount: serializer.fromJson<int>(json['reopenCount']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'category': serializer.toJson<String>(category),
      'status': serializer.toJson<String>(status),
      'noteEncrypted': serializer.toJson<String>(noteEncrypted),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
      'reopenCount': serializer.toJson<int>(reopenCount),
    };
  }

  SupportTicket copyWith({
    String? id,
    String? category,
    String? status,
    String? noteEncrypted,
    int? createdAtMs,
    int? updatedAtMs,
    int? reopenCount,
  }) => SupportTicket(
    id: id ?? this.id,
    category: category ?? this.category,
    status: status ?? this.status,
    noteEncrypted: noteEncrypted ?? this.noteEncrypted,
    createdAtMs: createdAtMs ?? this.createdAtMs,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    reopenCount: reopenCount ?? this.reopenCount,
  );
  SupportTicket copyWithCompanion(SupportTicketsCompanion data) {
    return SupportTicket(
      id: data.id.present ? data.id.value : this.id,
      category: data.category.present ? data.category.value : this.category,
      status: data.status.present ? data.status.value : this.status,
      noteEncrypted: data.noteEncrypted.present
          ? data.noteEncrypted.value
          : this.noteEncrypted,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
      reopenCount: data.reopenCount.present
          ? data.reopenCount.value
          : this.reopenCount,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SupportTicket(')
          ..write('id: $id, ')
          ..write('category: $category, ')
          ..write('status: $status, ')
          ..write('noteEncrypted: $noteEncrypted, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('reopenCount: $reopenCount')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    category,
    status,
    noteEncrypted,
    createdAtMs,
    updatedAtMs,
    reopenCount,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SupportTicket &&
          other.id == this.id &&
          other.category == this.category &&
          other.status == this.status &&
          other.noteEncrypted == this.noteEncrypted &&
          other.createdAtMs == this.createdAtMs &&
          other.updatedAtMs == this.updatedAtMs &&
          other.reopenCount == this.reopenCount);
}

class SupportTicketsCompanion extends UpdateCompanion<SupportTicket> {
  final Value<String> id;
  final Value<String> category;
  final Value<String> status;
  final Value<String> noteEncrypted;
  final Value<int> createdAtMs;
  final Value<int> updatedAtMs;
  final Value<int> reopenCount;
  final Value<int> rowid;
  const SupportTicketsCompanion({
    this.id = const Value.absent(),
    this.category = const Value.absent(),
    this.status = const Value.absent(),
    this.noteEncrypted = const Value.absent(),
    this.createdAtMs = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.reopenCount = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SupportTicketsCompanion.insert({
    required String id,
    required String category,
    required String status,
    this.noteEncrypted = const Value.absent(),
    required int createdAtMs,
    required int updatedAtMs,
    this.reopenCount = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       category = Value(category),
       status = Value(status),
       createdAtMs = Value(createdAtMs),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<SupportTicket> custom({
    Expression<String>? id,
    Expression<String>? category,
    Expression<String>? status,
    Expression<String>? noteEncrypted,
    Expression<int>? createdAtMs,
    Expression<int>? updatedAtMs,
    Expression<int>? reopenCount,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (category != null) 'category': category,
      if (status != null) 'status': status,
      if (noteEncrypted != null) 'note_encrypted': noteEncrypted,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (reopenCount != null) 'reopen_count': reopenCount,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SupportTicketsCompanion copyWith({
    Value<String>? id,
    Value<String>? category,
    Value<String>? status,
    Value<String>? noteEncrypted,
    Value<int>? createdAtMs,
    Value<int>? updatedAtMs,
    Value<int>? reopenCount,
    Value<int>? rowid,
  }) {
    return SupportTicketsCompanion(
      id: id ?? this.id,
      category: category ?? this.category,
      status: status ?? this.status,
      noteEncrypted: noteEncrypted ?? this.noteEncrypted,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      reopenCount: reopenCount ?? this.reopenCount,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (noteEncrypted.present) {
      map['note_encrypted'] = Variable<String>(noteEncrypted.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (reopenCount.present) {
      map['reopen_count'] = Variable<int>(reopenCount.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SupportTicketsCompanion(')
          ..write('id: $id, ')
          ..write('category: $category, ')
          ..write('status: $status, ')
          ..write('noteEncrypted: $noteEncrypted, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('reopenCount: $reopenCount, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$RecoveryDatabase extends GeneratedDatabase {
  _$RecoveryDatabase(QueryExecutor e) : super(e);
  $RecoveryDatabaseManager get managers => $RecoveryDatabaseManager(this);
  late final $ProfilesTable profiles = $ProfilesTable(this);
  late final $CountersTable counters = $CountersTable(this);
  late final $JournalEntriesTable journalEntries = $JournalEntriesTable(this);
  late final $ConstellationPointsTable constellationPoints =
      $ConstellationPointsTable(this);
  late final $WeeklyGoalsTable weeklyGoals = $WeeklyGoalsTable(this);
  late final $WellnessCheckInsTable wellnessCheckIns = $WellnessCheckInsTable(
    this,
  );
  late final $RecoveryPetsTable recoveryPets = $RecoveryPetsTable(this);
  late final $PetEventsTable petEvents = $PetEventsTable(this);
  late final $FeedPostsTable feedPosts = $FeedPostsTable(this);
  late final $FellowshipSyncsTable fellowshipSyncs = $FellowshipSyncsTable(
    this,
  );
  late final $ActiveRaidsTable activeRaids = $ActiveRaidsTable(this);
  late final $RecoveryActionsTable recoveryActions = $RecoveryActionsTable(
    this,
  );
  late final $RewardReceiptsTable rewardReceipts = $RewardReceiptsTable(this);
  late final $RaidDamageReceiptsTable raidDamageReceipts =
      $RaidDamageReceiptsTable(this);
  late final $RaidVictoryReceiptsTable raidVictoryReceipts =
      $RaidVictoryReceiptsTable(this);
  late final $CircleOutboxEntriesTable circleOutboxEntries =
      $CircleOutboxEntriesTable(this);
  late final $CravingLogsTable cravingLogs = $CravingLogsTable(this);
  late final $CounterLapsesTable counterLapses = $CounterLapsesTable(this);
  late final $EncryptedWorksheetsTable encryptedWorksheets =
      $EncryptedWorksheetsTable(this);
  late final $MetaprogressionStatesTable metaprogressionStates =
      $MetaprogressionStatesTable(this);
  late final $SyncOutboxEntriesTable syncOutboxEntries =
      $SyncOutboxEntriesTable(this);
  late final $SupportTicketsTable supportTickets = $SupportTicketsTable(this);
  late final Index idxJournalTs = Index(
    'idx_journal_ts',
    'CREATE INDEX idx_journal_ts ON journal_entries (timestamp)',
  );
  late final Index idxPointsTs = Index(
    'idx_points_ts',
    'CREATE INDEX idx_points_ts ON constellation_points (timestamp)',
  );
  late final Index idxCheckinTs = Index(
    'idx_checkin_ts',
    'CREATE INDEX idx_checkin_ts ON wellness_check_ins (timestamp)',
  );
  late final Index idxPetEventsPetTs = Index(
    'idx_pet_events_pet_ts',
    'CREATE INDEX idx_pet_events_pet_ts ON pet_events (pet_id, timestamp)',
  );
  late final Index idxFeedStatusCreated = Index(
    'idx_feed_status_created',
    'CREATE INDEX idx_feed_status_created ON feed_posts (status, created_at)',
  );
  late final Index idxFeedFlag = Index(
    'idx_feed_flag',
    'CREATE INDEX idx_feed_flag ON feed_posts (flag_count)',
  );
  late final Index idxSyncPeerTs = Index(
    'idx_sync_peer_ts',
    'CREATE INDEX idx_sync_peer_ts ON fellowship_syncs (peer_alias, timestamp)',
  );
  late final Index idxSyncKeyTs = Index(
    'idx_sync_key_ts',
    'CREATE INDEX idx_sync_key_ts ON fellowship_syncs (peer_key_b64, timestamp)',
  );
  late final Index idxCircleOutboxStatus = Index(
    'idx_circle_outbox_status',
    'CREATE INDEX idx_circle_outbox_status ON circle_outbox_entries (status, created_at_utc_ms)',
  );
  late final Index idxCravingTs = Index(
    'idx_craving_ts',
    'CREATE INDEX idx_craving_ts ON craving_logs (created_at_utc_ms)',
  );
  late final Index idxLapseCounterTs = Index(
    'idx_lapse_counter_ts',
    'CREATE INDEX idx_lapse_counter_ts ON counter_lapses (counter_id, lapse_ms)',
  );
  late final Index idxSyncOutboxOwnerSeq = Index(
    'idx_sync_outbox_owner_seq',
    'CREATE INDEX idx_sync_outbox_owner_seq ON sync_outbox_entries (owner_key_hash, sequence)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    profiles,
    counters,
    journalEntries,
    constellationPoints,
    weeklyGoals,
    wellnessCheckIns,
    recoveryPets,
    petEvents,
    feedPosts,
    fellowshipSyncs,
    activeRaids,
    recoveryActions,
    rewardReceipts,
    raidDamageReceipts,
    raidVictoryReceipts,
    circleOutboxEntries,
    cravingLogs,
    counterLapses,
    encryptedWorksheets,
    metaprogressionStates,
    syncOutboxEntries,
    supportTickets,
    idxJournalTs,
    idxPointsTs,
    idxCheckinTs,
    idxPetEventsPetTs,
    idxFeedStatusCreated,
    idxFeedFlag,
    idxSyncPeerTs,
    idxSyncKeyTs,
    idxCircleOutboxStatus,
    idxCravingTs,
    idxLapseCounterTs,
    idxSyncOutboxOwnerSeq,
  ];
}

typedef $$ProfilesTableCreateCompanionBuilder =
    ProfilesCompanion Function({
      required String id,
      Value<String?> anonymousUsername,
      required int createdAt,
      Value<bool> biometricLockEnabled,
      required String selectedGoals,
      required String activePaths,
      Value<String?> selectedValues,
      Value<String?> sponsorPhone,
      Value<String?> customHelpPhone,
      Value<String?> personalityJson,
      Value<int> rowid,
    });
typedef $$ProfilesTableUpdateCompanionBuilder =
    ProfilesCompanion Function({
      Value<String> id,
      Value<String?> anonymousUsername,
      Value<int> createdAt,
      Value<bool> biometricLockEnabled,
      Value<String> selectedGoals,
      Value<String> activePaths,
      Value<String?> selectedValues,
      Value<String?> sponsorPhone,
      Value<String?> customHelpPhone,
      Value<String?> personalityJson,
      Value<int> rowid,
    });

class $$ProfilesTableFilterComposer
    extends Composer<_$RecoveryDatabase, $ProfilesTable> {
  $$ProfilesTableFilterComposer({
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

  ColumnFilters<String> get anonymousUsername => $composableBuilder(
    column: $table.anonymousUsername,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get biometricLockEnabled => $composableBuilder(
    column: $table.biometricLockEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get selectedGoals => $composableBuilder(
    column: $table.selectedGoals,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get activePaths => $composableBuilder(
    column: $table.activePaths,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get selectedValues => $composableBuilder(
    column: $table.selectedValues,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sponsorPhone => $composableBuilder(
    column: $table.sponsorPhone,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get customHelpPhone => $composableBuilder(
    column: $table.customHelpPhone,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get personalityJson => $composableBuilder(
    column: $table.personalityJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ProfilesTableOrderingComposer
    extends Composer<_$RecoveryDatabase, $ProfilesTable> {
  $$ProfilesTableOrderingComposer({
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

  ColumnOrderings<String> get anonymousUsername => $composableBuilder(
    column: $table.anonymousUsername,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get biometricLockEnabled => $composableBuilder(
    column: $table.biometricLockEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get selectedGoals => $composableBuilder(
    column: $table.selectedGoals,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get activePaths => $composableBuilder(
    column: $table.activePaths,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get selectedValues => $composableBuilder(
    column: $table.selectedValues,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sponsorPhone => $composableBuilder(
    column: $table.sponsorPhone,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get customHelpPhone => $composableBuilder(
    column: $table.customHelpPhone,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get personalityJson => $composableBuilder(
    column: $table.personalityJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ProfilesTableAnnotationComposer
    extends Composer<_$RecoveryDatabase, $ProfilesTable> {
  $$ProfilesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get anonymousUsername => $composableBuilder(
    column: $table.anonymousUsername,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<bool> get biometricLockEnabled => $composableBuilder(
    column: $table.biometricLockEnabled,
    builder: (column) => column,
  );

  GeneratedColumn<String> get selectedGoals => $composableBuilder(
    column: $table.selectedGoals,
    builder: (column) => column,
  );

  GeneratedColumn<String> get activePaths => $composableBuilder(
    column: $table.activePaths,
    builder: (column) => column,
  );

  GeneratedColumn<String> get selectedValues => $composableBuilder(
    column: $table.selectedValues,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sponsorPhone => $composableBuilder(
    column: $table.sponsorPhone,
    builder: (column) => column,
  );

  GeneratedColumn<String> get customHelpPhone => $composableBuilder(
    column: $table.customHelpPhone,
    builder: (column) => column,
  );

  GeneratedColumn<String> get personalityJson => $composableBuilder(
    column: $table.personalityJson,
    builder: (column) => column,
  );
}

class $$ProfilesTableTableManager
    extends
        RootTableManager<
          _$RecoveryDatabase,
          $ProfilesTable,
          Profile,
          $$ProfilesTableFilterComposer,
          $$ProfilesTableOrderingComposer,
          $$ProfilesTableAnnotationComposer,
          $$ProfilesTableCreateCompanionBuilder,
          $$ProfilesTableUpdateCompanionBuilder,
          (
            Profile,
            BaseReferences<_$RecoveryDatabase, $ProfilesTable, Profile>,
          ),
          Profile,
          PrefetchHooks Function()
        > {
  $$ProfilesTableTableManager(_$RecoveryDatabase db, $ProfilesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ProfilesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ProfilesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ProfilesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> anonymousUsername = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<bool> biometricLockEnabled = const Value.absent(),
                Value<String> selectedGoals = const Value.absent(),
                Value<String> activePaths = const Value.absent(),
                Value<String?> selectedValues = const Value.absent(),
                Value<String?> sponsorPhone = const Value.absent(),
                Value<String?> customHelpPhone = const Value.absent(),
                Value<String?> personalityJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProfilesCompanion(
                id: id,
                anonymousUsername: anonymousUsername,
                createdAt: createdAt,
                biometricLockEnabled: biometricLockEnabled,
                selectedGoals: selectedGoals,
                activePaths: activePaths,
                selectedValues: selectedValues,
                sponsorPhone: sponsorPhone,
                customHelpPhone: customHelpPhone,
                personalityJson: personalityJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> anonymousUsername = const Value.absent(),
                required int createdAt,
                Value<bool> biometricLockEnabled = const Value.absent(),
                required String selectedGoals,
                required String activePaths,
                Value<String?> selectedValues = const Value.absent(),
                Value<String?> sponsorPhone = const Value.absent(),
                Value<String?> customHelpPhone = const Value.absent(),
                Value<String?> personalityJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProfilesCompanion.insert(
                id: id,
                anonymousUsername: anonymousUsername,
                createdAt: createdAt,
                biometricLockEnabled: biometricLockEnabled,
                selectedGoals: selectedGoals,
                activePaths: activePaths,
                selectedValues: selectedValues,
                sponsorPhone: sponsorPhone,
                customHelpPhone: customHelpPhone,
                personalityJson: personalityJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ProfilesTableProcessedTableManager =
    ProcessedTableManager<
      _$RecoveryDatabase,
      $ProfilesTable,
      Profile,
      $$ProfilesTableFilterComposer,
      $$ProfilesTableOrderingComposer,
      $$ProfilesTableAnnotationComposer,
      $$ProfilesTableCreateCompanionBuilder,
      $$ProfilesTableUpdateCompanionBuilder,
      (Profile, BaseReferences<_$RecoveryDatabase, $ProfilesTable, Profile>),
      Profile,
      PrefetchHooks Function()
    >;
typedef $$CountersTableCreateCompanionBuilder =
    CountersCompanion Function({
      required String id,
      required String label,
      required int startDateTime,
      Value<bool> isActive,
      Value<double> dailyCost,
      Value<int> rowid,
    });
typedef $$CountersTableUpdateCompanionBuilder =
    CountersCompanion Function({
      Value<String> id,
      Value<String> label,
      Value<int> startDateTime,
      Value<bool> isActive,
      Value<double> dailyCost,
      Value<int> rowid,
    });

class $$CountersTableFilterComposer
    extends Composer<_$RecoveryDatabase, $CountersTable> {
  $$CountersTableFilterComposer({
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

  ColumnFilters<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get startDateTime => $composableBuilder(
    column: $table.startDateTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isActive => $composableBuilder(
    column: $table.isActive,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get dailyCost => $composableBuilder(
    column: $table.dailyCost,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CountersTableOrderingComposer
    extends Composer<_$RecoveryDatabase, $CountersTable> {
  $$CountersTableOrderingComposer({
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

  ColumnOrderings<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get startDateTime => $composableBuilder(
    column: $table.startDateTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isActive => $composableBuilder(
    column: $table.isActive,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get dailyCost => $composableBuilder(
    column: $table.dailyCost,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CountersTableAnnotationComposer
    extends Composer<_$RecoveryDatabase, $CountersTable> {
  $$CountersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get label =>
      $composableBuilder(column: $table.label, builder: (column) => column);

  GeneratedColumn<int> get startDateTime => $composableBuilder(
    column: $table.startDateTime,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isActive =>
      $composableBuilder(column: $table.isActive, builder: (column) => column);

  GeneratedColumn<double> get dailyCost =>
      $composableBuilder(column: $table.dailyCost, builder: (column) => column);
}

class $$CountersTableTableManager
    extends
        RootTableManager<
          _$RecoveryDatabase,
          $CountersTable,
          Counter,
          $$CountersTableFilterComposer,
          $$CountersTableOrderingComposer,
          $$CountersTableAnnotationComposer,
          $$CountersTableCreateCompanionBuilder,
          $$CountersTableUpdateCompanionBuilder,
          (
            Counter,
            BaseReferences<_$RecoveryDatabase, $CountersTable, Counter>,
          ),
          Counter,
          PrefetchHooks Function()
        > {
  $$CountersTableTableManager(_$RecoveryDatabase db, $CountersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CountersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CountersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CountersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> label = const Value.absent(),
                Value<int> startDateTime = const Value.absent(),
                Value<bool> isActive = const Value.absent(),
                Value<double> dailyCost = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CountersCompanion(
                id: id,
                label: label,
                startDateTime: startDateTime,
                isActive: isActive,
                dailyCost: dailyCost,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String label,
                required int startDateTime,
                Value<bool> isActive = const Value.absent(),
                Value<double> dailyCost = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CountersCompanion.insert(
                id: id,
                label: label,
                startDateTime: startDateTime,
                isActive: isActive,
                dailyCost: dailyCost,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CountersTableProcessedTableManager =
    ProcessedTableManager<
      _$RecoveryDatabase,
      $CountersTable,
      Counter,
      $$CountersTableFilterComposer,
      $$CountersTableOrderingComposer,
      $$CountersTableAnnotationComposer,
      $$CountersTableCreateCompanionBuilder,
      $$CountersTableUpdateCompanionBuilder,
      (Counter, BaseReferences<_$RecoveryDatabase, $CountersTable, Counter>),
      Counter,
      PrefetchHooks Function()
    >;
typedef $$JournalEntriesTableCreateCompanionBuilder =
    JournalEntriesCompanion Function({
      required String id,
      required int timestamp,
      required int moodRating,
      required String contentEncrypted,
      Value<bool> isSyncedToCloud,
      Value<String?> labelsEncrypted,
      Value<int> rowid,
    });
typedef $$JournalEntriesTableUpdateCompanionBuilder =
    JournalEntriesCompanion Function({
      Value<String> id,
      Value<int> timestamp,
      Value<int> moodRating,
      Value<String> contentEncrypted,
      Value<bool> isSyncedToCloud,
      Value<String?> labelsEncrypted,
      Value<int> rowid,
    });

class $$JournalEntriesTableFilterComposer
    extends Composer<_$RecoveryDatabase, $JournalEntriesTable> {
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

  ColumnFilters<int> get timestamp => $composableBuilder(
    column: $table.timestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get moodRating => $composableBuilder(
    column: $table.moodRating,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get contentEncrypted => $composableBuilder(
    column: $table.contentEncrypted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isSyncedToCloud => $composableBuilder(
    column: $table.isSyncedToCloud,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get labelsEncrypted => $composableBuilder(
    column: $table.labelsEncrypted,
    builder: (column) => ColumnFilters(column),
  );
}

class $$JournalEntriesTableOrderingComposer
    extends Composer<_$RecoveryDatabase, $JournalEntriesTable> {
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

  ColumnOrderings<int> get timestamp => $composableBuilder(
    column: $table.timestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get moodRating => $composableBuilder(
    column: $table.moodRating,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contentEncrypted => $composableBuilder(
    column: $table.contentEncrypted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isSyncedToCloud => $composableBuilder(
    column: $table.isSyncedToCloud,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get labelsEncrypted => $composableBuilder(
    column: $table.labelsEncrypted,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$JournalEntriesTableAnnotationComposer
    extends Composer<_$RecoveryDatabase, $JournalEntriesTable> {
  $$JournalEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get timestamp =>
      $composableBuilder(column: $table.timestamp, builder: (column) => column);

  GeneratedColumn<int> get moodRating => $composableBuilder(
    column: $table.moodRating,
    builder: (column) => column,
  );

  GeneratedColumn<String> get contentEncrypted => $composableBuilder(
    column: $table.contentEncrypted,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isSyncedToCloud => $composableBuilder(
    column: $table.isSyncedToCloud,
    builder: (column) => column,
  );

  GeneratedColumn<String> get labelsEncrypted => $composableBuilder(
    column: $table.labelsEncrypted,
    builder: (column) => column,
  );
}

class $$JournalEntriesTableTableManager
    extends
        RootTableManager<
          _$RecoveryDatabase,
          $JournalEntriesTable,
          JournalEntry,
          $$JournalEntriesTableFilterComposer,
          $$JournalEntriesTableOrderingComposer,
          $$JournalEntriesTableAnnotationComposer,
          $$JournalEntriesTableCreateCompanionBuilder,
          $$JournalEntriesTableUpdateCompanionBuilder,
          (
            JournalEntry,
            BaseReferences<
              _$RecoveryDatabase,
              $JournalEntriesTable,
              JournalEntry
            >,
          ),
          JournalEntry,
          PrefetchHooks Function()
        > {
  $$JournalEntriesTableTableManager(
    _$RecoveryDatabase db,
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
                Value<int> timestamp = const Value.absent(),
                Value<int> moodRating = const Value.absent(),
                Value<String> contentEncrypted = const Value.absent(),
                Value<bool> isSyncedToCloud = const Value.absent(),
                Value<String?> labelsEncrypted = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => JournalEntriesCompanion(
                id: id,
                timestamp: timestamp,
                moodRating: moodRating,
                contentEncrypted: contentEncrypted,
                isSyncedToCloud: isSyncedToCloud,
                labelsEncrypted: labelsEncrypted,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required int timestamp,
                required int moodRating,
                required String contentEncrypted,
                Value<bool> isSyncedToCloud = const Value.absent(),
                Value<String?> labelsEncrypted = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => JournalEntriesCompanion.insert(
                id: id,
                timestamp: timestamp,
                moodRating: moodRating,
                contentEncrypted: contentEncrypted,
                isSyncedToCloud: isSyncedToCloud,
                labelsEncrypted: labelsEncrypted,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$JournalEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$RecoveryDatabase,
      $JournalEntriesTable,
      JournalEntry,
      $$JournalEntriesTableFilterComposer,
      $$JournalEntriesTableOrderingComposer,
      $$JournalEntriesTableAnnotationComposer,
      $$JournalEntriesTableCreateCompanionBuilder,
      $$JournalEntriesTableUpdateCompanionBuilder,
      (
        JournalEntry,
        BaseReferences<_$RecoveryDatabase, $JournalEntriesTable, JournalEntry>,
      ),
      JournalEntry,
      PrefetchHooks Function()
    >;
typedef $$ConstellationPointsTableCreateCompanionBuilder =
    ConstellationPointsCompanion Function({
      required String id,
      required String title,
      required String category,
      required int timestamp,
      required double positionX,
      required double positionY,
      Value<int> rowid,
    });
typedef $$ConstellationPointsTableUpdateCompanionBuilder =
    ConstellationPointsCompanion Function({
      Value<String> id,
      Value<String> title,
      Value<String> category,
      Value<int> timestamp,
      Value<double> positionX,
      Value<double> positionY,
      Value<int> rowid,
    });

class $$ConstellationPointsTableFilterComposer
    extends Composer<_$RecoveryDatabase, $ConstellationPointsTable> {
  $$ConstellationPointsTableFilterComposer({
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

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get timestamp => $composableBuilder(
    column: $table.timestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get positionX => $composableBuilder(
    column: $table.positionX,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get positionY => $composableBuilder(
    column: $table.positionY,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ConstellationPointsTableOrderingComposer
    extends Composer<_$RecoveryDatabase, $ConstellationPointsTable> {
  $$ConstellationPointsTableOrderingComposer({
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

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get timestamp => $composableBuilder(
    column: $table.timestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get positionX => $composableBuilder(
    column: $table.positionX,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get positionY => $composableBuilder(
    column: $table.positionY,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ConstellationPointsTableAnnotationComposer
    extends Composer<_$RecoveryDatabase, $ConstellationPointsTable> {
  $$ConstellationPointsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<int> get timestamp =>
      $composableBuilder(column: $table.timestamp, builder: (column) => column);

  GeneratedColumn<double> get positionX =>
      $composableBuilder(column: $table.positionX, builder: (column) => column);

  GeneratedColumn<double> get positionY =>
      $composableBuilder(column: $table.positionY, builder: (column) => column);
}

class $$ConstellationPointsTableTableManager
    extends
        RootTableManager<
          _$RecoveryDatabase,
          $ConstellationPointsTable,
          ConstellationPoint,
          $$ConstellationPointsTableFilterComposer,
          $$ConstellationPointsTableOrderingComposer,
          $$ConstellationPointsTableAnnotationComposer,
          $$ConstellationPointsTableCreateCompanionBuilder,
          $$ConstellationPointsTableUpdateCompanionBuilder,
          (
            ConstellationPoint,
            BaseReferences<
              _$RecoveryDatabase,
              $ConstellationPointsTable,
              ConstellationPoint
            >,
          ),
          ConstellationPoint,
          PrefetchHooks Function()
        > {
  $$ConstellationPointsTableTableManager(
    _$RecoveryDatabase db,
    $ConstellationPointsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ConstellationPointsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ConstellationPointsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$ConstellationPointsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<int> timestamp = const Value.absent(),
                Value<double> positionX = const Value.absent(),
                Value<double> positionY = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ConstellationPointsCompanion(
                id: id,
                title: title,
                category: category,
                timestamp: timestamp,
                positionX: positionX,
                positionY: positionY,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String title,
                required String category,
                required int timestamp,
                required double positionX,
                required double positionY,
                Value<int> rowid = const Value.absent(),
              }) => ConstellationPointsCompanion.insert(
                id: id,
                title: title,
                category: category,
                timestamp: timestamp,
                positionX: positionX,
                positionY: positionY,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ConstellationPointsTableProcessedTableManager =
    ProcessedTableManager<
      _$RecoveryDatabase,
      $ConstellationPointsTable,
      ConstellationPoint,
      $$ConstellationPointsTableFilterComposer,
      $$ConstellationPointsTableOrderingComposer,
      $$ConstellationPointsTableAnnotationComposer,
      $$ConstellationPointsTableCreateCompanionBuilder,
      $$ConstellationPointsTableUpdateCompanionBuilder,
      (
        ConstellationPoint,
        BaseReferences<
          _$RecoveryDatabase,
          $ConstellationPointsTable,
          ConstellationPoint
        >,
      ),
      ConstellationPoint,
      PrefetchHooks Function()
    >;
typedef $$WeeklyGoalsTableCreateCompanionBuilder =
    WeeklyGoalsCompanion Function({
      required String id,
      required String title,
      required int targetCount,
      Value<int> currentCount,
      Value<bool> isCompleted,
      Value<int> rowid,
    });
typedef $$WeeklyGoalsTableUpdateCompanionBuilder =
    WeeklyGoalsCompanion Function({
      Value<String> id,
      Value<String> title,
      Value<int> targetCount,
      Value<int> currentCount,
      Value<bool> isCompleted,
      Value<int> rowid,
    });

class $$WeeklyGoalsTableFilterComposer
    extends Composer<_$RecoveryDatabase, $WeeklyGoalsTable> {
  $$WeeklyGoalsTableFilterComposer({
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

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get targetCount => $composableBuilder(
    column: $table.targetCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get currentCount => $composableBuilder(
    column: $table.currentCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isCompleted => $composableBuilder(
    column: $table.isCompleted,
    builder: (column) => ColumnFilters(column),
  );
}

class $$WeeklyGoalsTableOrderingComposer
    extends Composer<_$RecoveryDatabase, $WeeklyGoalsTable> {
  $$WeeklyGoalsTableOrderingComposer({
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

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get targetCount => $composableBuilder(
    column: $table.targetCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get currentCount => $composableBuilder(
    column: $table.currentCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isCompleted => $composableBuilder(
    column: $table.isCompleted,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$WeeklyGoalsTableAnnotationComposer
    extends Composer<_$RecoveryDatabase, $WeeklyGoalsTable> {
  $$WeeklyGoalsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<int> get targetCount => $composableBuilder(
    column: $table.targetCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get currentCount => $composableBuilder(
    column: $table.currentCount,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isCompleted => $composableBuilder(
    column: $table.isCompleted,
    builder: (column) => column,
  );
}

class $$WeeklyGoalsTableTableManager
    extends
        RootTableManager<
          _$RecoveryDatabase,
          $WeeklyGoalsTable,
          WeeklyGoal,
          $$WeeklyGoalsTableFilterComposer,
          $$WeeklyGoalsTableOrderingComposer,
          $$WeeklyGoalsTableAnnotationComposer,
          $$WeeklyGoalsTableCreateCompanionBuilder,
          $$WeeklyGoalsTableUpdateCompanionBuilder,
          (
            WeeklyGoal,
            BaseReferences<_$RecoveryDatabase, $WeeklyGoalsTable, WeeklyGoal>,
          ),
          WeeklyGoal,
          PrefetchHooks Function()
        > {
  $$WeeklyGoalsTableTableManager(_$RecoveryDatabase db, $WeeklyGoalsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WeeklyGoalsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WeeklyGoalsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WeeklyGoalsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<int> targetCount = const Value.absent(),
                Value<int> currentCount = const Value.absent(),
                Value<bool> isCompleted = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WeeklyGoalsCompanion(
                id: id,
                title: title,
                targetCount: targetCount,
                currentCount: currentCount,
                isCompleted: isCompleted,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String title,
                required int targetCount,
                Value<int> currentCount = const Value.absent(),
                Value<bool> isCompleted = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WeeklyGoalsCompanion.insert(
                id: id,
                title: title,
                targetCount: targetCount,
                currentCount: currentCount,
                isCompleted: isCompleted,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$WeeklyGoalsTableProcessedTableManager =
    ProcessedTableManager<
      _$RecoveryDatabase,
      $WeeklyGoalsTable,
      WeeklyGoal,
      $$WeeklyGoalsTableFilterComposer,
      $$WeeklyGoalsTableOrderingComposer,
      $$WeeklyGoalsTableAnnotationComposer,
      $$WeeklyGoalsTableCreateCompanionBuilder,
      $$WeeklyGoalsTableUpdateCompanionBuilder,
      (
        WeeklyGoal,
        BaseReferences<_$RecoveryDatabase, $WeeklyGoalsTable, WeeklyGoal>,
      ),
      WeeklyGoal,
      PrefetchHooks Function()
    >;
typedef $$WellnessCheckInsTableCreateCompanionBuilder =
    WellnessCheckInsCompanion Function({
      required String id,
      required int timestamp,
      required double spiritual,
      required double intellectual,
      required double emotional,
      required double physical,
      required double social,
      required double occupational,
      Value<int> rowid,
    });
typedef $$WellnessCheckInsTableUpdateCompanionBuilder =
    WellnessCheckInsCompanion Function({
      Value<String> id,
      Value<int> timestamp,
      Value<double> spiritual,
      Value<double> intellectual,
      Value<double> emotional,
      Value<double> physical,
      Value<double> social,
      Value<double> occupational,
      Value<int> rowid,
    });

class $$WellnessCheckInsTableFilterComposer
    extends Composer<_$RecoveryDatabase, $WellnessCheckInsTable> {
  $$WellnessCheckInsTableFilterComposer({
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

  ColumnFilters<int> get timestamp => $composableBuilder(
    column: $table.timestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get spiritual => $composableBuilder(
    column: $table.spiritual,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get intellectual => $composableBuilder(
    column: $table.intellectual,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get emotional => $composableBuilder(
    column: $table.emotional,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get physical => $composableBuilder(
    column: $table.physical,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get social => $composableBuilder(
    column: $table.social,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get occupational => $composableBuilder(
    column: $table.occupational,
    builder: (column) => ColumnFilters(column),
  );
}

class $$WellnessCheckInsTableOrderingComposer
    extends Composer<_$RecoveryDatabase, $WellnessCheckInsTable> {
  $$WellnessCheckInsTableOrderingComposer({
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

  ColumnOrderings<int> get timestamp => $composableBuilder(
    column: $table.timestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get spiritual => $composableBuilder(
    column: $table.spiritual,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get intellectual => $composableBuilder(
    column: $table.intellectual,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get emotional => $composableBuilder(
    column: $table.emotional,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get physical => $composableBuilder(
    column: $table.physical,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get social => $composableBuilder(
    column: $table.social,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get occupational => $composableBuilder(
    column: $table.occupational,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$WellnessCheckInsTableAnnotationComposer
    extends Composer<_$RecoveryDatabase, $WellnessCheckInsTable> {
  $$WellnessCheckInsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get timestamp =>
      $composableBuilder(column: $table.timestamp, builder: (column) => column);

  GeneratedColumn<double> get spiritual =>
      $composableBuilder(column: $table.spiritual, builder: (column) => column);

  GeneratedColumn<double> get intellectual => $composableBuilder(
    column: $table.intellectual,
    builder: (column) => column,
  );

  GeneratedColumn<double> get emotional =>
      $composableBuilder(column: $table.emotional, builder: (column) => column);

  GeneratedColumn<double> get physical =>
      $composableBuilder(column: $table.physical, builder: (column) => column);

  GeneratedColumn<double> get social =>
      $composableBuilder(column: $table.social, builder: (column) => column);

  GeneratedColumn<double> get occupational => $composableBuilder(
    column: $table.occupational,
    builder: (column) => column,
  );
}

class $$WellnessCheckInsTableTableManager
    extends
        RootTableManager<
          _$RecoveryDatabase,
          $WellnessCheckInsTable,
          WellnessCheckIn,
          $$WellnessCheckInsTableFilterComposer,
          $$WellnessCheckInsTableOrderingComposer,
          $$WellnessCheckInsTableAnnotationComposer,
          $$WellnessCheckInsTableCreateCompanionBuilder,
          $$WellnessCheckInsTableUpdateCompanionBuilder,
          (
            WellnessCheckIn,
            BaseReferences<
              _$RecoveryDatabase,
              $WellnessCheckInsTable,
              WellnessCheckIn
            >,
          ),
          WellnessCheckIn,
          PrefetchHooks Function()
        > {
  $$WellnessCheckInsTableTableManager(
    _$RecoveryDatabase db,
    $WellnessCheckInsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WellnessCheckInsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WellnessCheckInsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WellnessCheckInsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int> timestamp = const Value.absent(),
                Value<double> spiritual = const Value.absent(),
                Value<double> intellectual = const Value.absent(),
                Value<double> emotional = const Value.absent(),
                Value<double> physical = const Value.absent(),
                Value<double> social = const Value.absent(),
                Value<double> occupational = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WellnessCheckInsCompanion(
                id: id,
                timestamp: timestamp,
                spiritual: spiritual,
                intellectual: intellectual,
                emotional: emotional,
                physical: physical,
                social: social,
                occupational: occupational,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required int timestamp,
                required double spiritual,
                required double intellectual,
                required double emotional,
                required double physical,
                required double social,
                required double occupational,
                Value<int> rowid = const Value.absent(),
              }) => WellnessCheckInsCompanion.insert(
                id: id,
                timestamp: timestamp,
                spiritual: spiritual,
                intellectual: intellectual,
                emotional: emotional,
                physical: physical,
                social: social,
                occupational: occupational,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$WellnessCheckInsTableProcessedTableManager =
    ProcessedTableManager<
      _$RecoveryDatabase,
      $WellnessCheckInsTable,
      WellnessCheckIn,
      $$WellnessCheckInsTableFilterComposer,
      $$WellnessCheckInsTableOrderingComposer,
      $$WellnessCheckInsTableAnnotationComposer,
      $$WellnessCheckInsTableCreateCompanionBuilder,
      $$WellnessCheckInsTableUpdateCompanionBuilder,
      (
        WellnessCheckIn,
        BaseReferences<
          _$RecoveryDatabase,
          $WellnessCheckInsTable,
          WellnessCheckIn
        >,
      ),
      WellnessCheckIn,
      PrefetchHooks Function()
    >;
typedef $$RecoveryPetsTableCreateCompanionBuilder =
    RecoveryPetsCompanion Function({
      required String id,
      required String name,
      Value<String> speciesOrStyle,
      Value<double> energy,
      Value<double> bond,
      Value<String> mood,
      Value<int> sparks,
      Value<String> unlockedItems,
      Value<String> equippedOutfit,
      required int lastFedAt,
      required int createdAt,
      Value<String> equippedSlotsJson,
      Value<int> pathLevel,
      Value<int> pathXp,
      Value<int> rowid,
    });
typedef $$RecoveryPetsTableUpdateCompanionBuilder =
    RecoveryPetsCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> speciesOrStyle,
      Value<double> energy,
      Value<double> bond,
      Value<String> mood,
      Value<int> sparks,
      Value<String> unlockedItems,
      Value<String> equippedOutfit,
      Value<int> lastFedAt,
      Value<int> createdAt,
      Value<String> equippedSlotsJson,
      Value<int> pathLevel,
      Value<int> pathXp,
      Value<int> rowid,
    });

class $$RecoveryPetsTableFilterComposer
    extends Composer<_$RecoveryDatabase, $RecoveryPetsTable> {
  $$RecoveryPetsTableFilterComposer({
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

  ColumnFilters<String> get speciesOrStyle => $composableBuilder(
    column: $table.speciesOrStyle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get energy => $composableBuilder(
    column: $table.energy,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get bond => $composableBuilder(
    column: $table.bond,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mood => $composableBuilder(
    column: $table.mood,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sparks => $composableBuilder(
    column: $table.sparks,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get unlockedItems => $composableBuilder(
    column: $table.unlockedItems,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get equippedOutfit => $composableBuilder(
    column: $table.equippedOutfit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastFedAt => $composableBuilder(
    column: $table.lastFedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get equippedSlotsJson => $composableBuilder(
    column: $table.equippedSlotsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pathLevel => $composableBuilder(
    column: $table.pathLevel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pathXp => $composableBuilder(
    column: $table.pathXp,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RecoveryPetsTableOrderingComposer
    extends Composer<_$RecoveryDatabase, $RecoveryPetsTable> {
  $$RecoveryPetsTableOrderingComposer({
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

  ColumnOrderings<String> get speciesOrStyle => $composableBuilder(
    column: $table.speciesOrStyle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get energy => $composableBuilder(
    column: $table.energy,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get bond => $composableBuilder(
    column: $table.bond,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mood => $composableBuilder(
    column: $table.mood,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sparks => $composableBuilder(
    column: $table.sparks,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get unlockedItems => $composableBuilder(
    column: $table.unlockedItems,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get equippedOutfit => $composableBuilder(
    column: $table.equippedOutfit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastFedAt => $composableBuilder(
    column: $table.lastFedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get equippedSlotsJson => $composableBuilder(
    column: $table.equippedSlotsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pathLevel => $composableBuilder(
    column: $table.pathLevel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pathXp => $composableBuilder(
    column: $table.pathXp,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RecoveryPetsTableAnnotationComposer
    extends Composer<_$RecoveryDatabase, $RecoveryPetsTable> {
  $$RecoveryPetsTableAnnotationComposer({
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

  GeneratedColumn<String> get speciesOrStyle => $composableBuilder(
    column: $table.speciesOrStyle,
    builder: (column) => column,
  );

  GeneratedColumn<double> get energy =>
      $composableBuilder(column: $table.energy, builder: (column) => column);

  GeneratedColumn<double> get bond =>
      $composableBuilder(column: $table.bond, builder: (column) => column);

  GeneratedColumn<String> get mood =>
      $composableBuilder(column: $table.mood, builder: (column) => column);

  GeneratedColumn<int> get sparks =>
      $composableBuilder(column: $table.sparks, builder: (column) => column);

  GeneratedColumn<String> get unlockedItems => $composableBuilder(
    column: $table.unlockedItems,
    builder: (column) => column,
  );

  GeneratedColumn<String> get equippedOutfit => $composableBuilder(
    column: $table.equippedOutfit,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastFedAt =>
      $composableBuilder(column: $table.lastFedAt, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get equippedSlotsJson => $composableBuilder(
    column: $table.equippedSlotsJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get pathLevel =>
      $composableBuilder(column: $table.pathLevel, builder: (column) => column);

  GeneratedColumn<int> get pathXp =>
      $composableBuilder(column: $table.pathXp, builder: (column) => column);
}

class $$RecoveryPetsTableTableManager
    extends
        RootTableManager<
          _$RecoveryDatabase,
          $RecoveryPetsTable,
          RecoveryPetRow,
          $$RecoveryPetsTableFilterComposer,
          $$RecoveryPetsTableOrderingComposer,
          $$RecoveryPetsTableAnnotationComposer,
          $$RecoveryPetsTableCreateCompanionBuilder,
          $$RecoveryPetsTableUpdateCompanionBuilder,
          (
            RecoveryPetRow,
            BaseReferences<
              _$RecoveryDatabase,
              $RecoveryPetsTable,
              RecoveryPetRow
            >,
          ),
          RecoveryPetRow,
          PrefetchHooks Function()
        > {
  $$RecoveryPetsTableTableManager(
    _$RecoveryDatabase db,
    $RecoveryPetsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RecoveryPetsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RecoveryPetsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RecoveryPetsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> speciesOrStyle = const Value.absent(),
                Value<double> energy = const Value.absent(),
                Value<double> bond = const Value.absent(),
                Value<String> mood = const Value.absent(),
                Value<int> sparks = const Value.absent(),
                Value<String> unlockedItems = const Value.absent(),
                Value<String> equippedOutfit = const Value.absent(),
                Value<int> lastFedAt = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<String> equippedSlotsJson = const Value.absent(),
                Value<int> pathLevel = const Value.absent(),
                Value<int> pathXp = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RecoveryPetsCompanion(
                id: id,
                name: name,
                speciesOrStyle: speciesOrStyle,
                energy: energy,
                bond: bond,
                mood: mood,
                sparks: sparks,
                unlockedItems: unlockedItems,
                equippedOutfit: equippedOutfit,
                lastFedAt: lastFedAt,
                createdAt: createdAt,
                equippedSlotsJson: equippedSlotsJson,
                pathLevel: pathLevel,
                pathXp: pathXp,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                Value<String> speciesOrStyle = const Value.absent(),
                Value<double> energy = const Value.absent(),
                Value<double> bond = const Value.absent(),
                Value<String> mood = const Value.absent(),
                Value<int> sparks = const Value.absent(),
                Value<String> unlockedItems = const Value.absent(),
                Value<String> equippedOutfit = const Value.absent(),
                required int lastFedAt,
                required int createdAt,
                Value<String> equippedSlotsJson = const Value.absent(),
                Value<int> pathLevel = const Value.absent(),
                Value<int> pathXp = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RecoveryPetsCompanion.insert(
                id: id,
                name: name,
                speciesOrStyle: speciesOrStyle,
                energy: energy,
                bond: bond,
                mood: mood,
                sparks: sparks,
                unlockedItems: unlockedItems,
                equippedOutfit: equippedOutfit,
                lastFedAt: lastFedAt,
                createdAt: createdAt,
                equippedSlotsJson: equippedSlotsJson,
                pathLevel: pathLevel,
                pathXp: pathXp,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RecoveryPetsTableProcessedTableManager =
    ProcessedTableManager<
      _$RecoveryDatabase,
      $RecoveryPetsTable,
      RecoveryPetRow,
      $$RecoveryPetsTableFilterComposer,
      $$RecoveryPetsTableOrderingComposer,
      $$RecoveryPetsTableAnnotationComposer,
      $$RecoveryPetsTableCreateCompanionBuilder,
      $$RecoveryPetsTableUpdateCompanionBuilder,
      (
        RecoveryPetRow,
        BaseReferences<_$RecoveryDatabase, $RecoveryPetsTable, RecoveryPetRow>,
      ),
      RecoveryPetRow,
      PrefetchHooks Function()
    >;
typedef $$PetEventsTableCreateCompanionBuilder =
    PetEventsCompanion Function({
      required String id,
      required String petId,
      required String eventType,
      Value<int> sparksDelta,
      required int timestamp,
      Value<String?> metaJson,
      Value<int> rowid,
    });
typedef $$PetEventsTableUpdateCompanionBuilder =
    PetEventsCompanion Function({
      Value<String> id,
      Value<String> petId,
      Value<String> eventType,
      Value<int> sparksDelta,
      Value<int> timestamp,
      Value<String?> metaJson,
      Value<int> rowid,
    });

class $$PetEventsTableFilterComposer
    extends Composer<_$RecoveryDatabase, $PetEventsTable> {
  $$PetEventsTableFilterComposer({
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

  ColumnFilters<String> get petId => $composableBuilder(
    column: $table.petId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get eventType => $composableBuilder(
    column: $table.eventType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sparksDelta => $composableBuilder(
    column: $table.sparksDelta,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get timestamp => $composableBuilder(
    column: $table.timestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get metaJson => $composableBuilder(
    column: $table.metaJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PetEventsTableOrderingComposer
    extends Composer<_$RecoveryDatabase, $PetEventsTable> {
  $$PetEventsTableOrderingComposer({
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

  ColumnOrderings<String> get petId => $composableBuilder(
    column: $table.petId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get eventType => $composableBuilder(
    column: $table.eventType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sparksDelta => $composableBuilder(
    column: $table.sparksDelta,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get timestamp => $composableBuilder(
    column: $table.timestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get metaJson => $composableBuilder(
    column: $table.metaJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PetEventsTableAnnotationComposer
    extends Composer<_$RecoveryDatabase, $PetEventsTable> {
  $$PetEventsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get petId =>
      $composableBuilder(column: $table.petId, builder: (column) => column);

  GeneratedColumn<String> get eventType =>
      $composableBuilder(column: $table.eventType, builder: (column) => column);

  GeneratedColumn<int> get sparksDelta => $composableBuilder(
    column: $table.sparksDelta,
    builder: (column) => column,
  );

  GeneratedColumn<int> get timestamp =>
      $composableBuilder(column: $table.timestamp, builder: (column) => column);

  GeneratedColumn<String> get metaJson =>
      $composableBuilder(column: $table.metaJson, builder: (column) => column);
}

class $$PetEventsTableTableManager
    extends
        RootTableManager<
          _$RecoveryDatabase,
          $PetEventsTable,
          PetEventRow,
          $$PetEventsTableFilterComposer,
          $$PetEventsTableOrderingComposer,
          $$PetEventsTableAnnotationComposer,
          $$PetEventsTableCreateCompanionBuilder,
          $$PetEventsTableUpdateCompanionBuilder,
          (
            PetEventRow,
            BaseReferences<_$RecoveryDatabase, $PetEventsTable, PetEventRow>,
          ),
          PetEventRow,
          PrefetchHooks Function()
        > {
  $$PetEventsTableTableManager(_$RecoveryDatabase db, $PetEventsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PetEventsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PetEventsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PetEventsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> petId = const Value.absent(),
                Value<String> eventType = const Value.absent(),
                Value<int> sparksDelta = const Value.absent(),
                Value<int> timestamp = const Value.absent(),
                Value<String?> metaJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PetEventsCompanion(
                id: id,
                petId: petId,
                eventType: eventType,
                sparksDelta: sparksDelta,
                timestamp: timestamp,
                metaJson: metaJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String petId,
                required String eventType,
                Value<int> sparksDelta = const Value.absent(),
                required int timestamp,
                Value<String?> metaJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PetEventsCompanion.insert(
                id: id,
                petId: petId,
                eventType: eventType,
                sparksDelta: sparksDelta,
                timestamp: timestamp,
                metaJson: metaJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PetEventsTableProcessedTableManager =
    ProcessedTableManager<
      _$RecoveryDatabase,
      $PetEventsTable,
      PetEventRow,
      $$PetEventsTableFilterComposer,
      $$PetEventsTableOrderingComposer,
      $$PetEventsTableAnnotationComposer,
      $$PetEventsTableCreateCompanionBuilder,
      $$PetEventsTableUpdateCompanionBuilder,
      (
        PetEventRow,
        BaseReferences<_$RecoveryDatabase, $PetEventsTable, PetEventRow>,
      ),
      PetEventRow,
      PrefetchHooks Function()
    >;
typedef $$FeedPostsTableCreateCompanionBuilder =
    FeedPostsCompanion Function({
      required String id,
      required String authorAlias,
      required String kind,
      required String body,
      Value<String?> shapeJson,
      Value<bool> needsSupport,
      Value<String> status,
      Value<int> flagCount,
      Value<int> strengthCount,
      Value<int> proudCount,
      Value<int> respectCount,
      required int createdAt,
      Value<bool> isMine,
      Value<int> rowid,
    });
typedef $$FeedPostsTableUpdateCompanionBuilder =
    FeedPostsCompanion Function({
      Value<String> id,
      Value<String> authorAlias,
      Value<String> kind,
      Value<String> body,
      Value<String?> shapeJson,
      Value<bool> needsSupport,
      Value<String> status,
      Value<int> flagCount,
      Value<int> strengthCount,
      Value<int> proudCount,
      Value<int> respectCount,
      Value<int> createdAt,
      Value<bool> isMine,
      Value<int> rowid,
    });

class $$FeedPostsTableFilterComposer
    extends Composer<_$RecoveryDatabase, $FeedPostsTable> {
  $$FeedPostsTableFilterComposer({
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

  ColumnFilters<String> get authorAlias => $composableBuilder(
    column: $table.authorAlias,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get shapeJson => $composableBuilder(
    column: $table.shapeJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get needsSupport => $composableBuilder(
    column: $table.needsSupport,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get flagCount => $composableBuilder(
    column: $table.flagCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get strengthCount => $composableBuilder(
    column: $table.strengthCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get proudCount => $composableBuilder(
    column: $table.proudCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get respectCount => $composableBuilder(
    column: $table.respectCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isMine => $composableBuilder(
    column: $table.isMine,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FeedPostsTableOrderingComposer
    extends Composer<_$RecoveryDatabase, $FeedPostsTable> {
  $$FeedPostsTableOrderingComposer({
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

  ColumnOrderings<String> get authorAlias => $composableBuilder(
    column: $table.authorAlias,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get shapeJson => $composableBuilder(
    column: $table.shapeJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get needsSupport => $composableBuilder(
    column: $table.needsSupport,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get flagCount => $composableBuilder(
    column: $table.flagCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get strengthCount => $composableBuilder(
    column: $table.strengthCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get proudCount => $composableBuilder(
    column: $table.proudCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get respectCount => $composableBuilder(
    column: $table.respectCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isMine => $composableBuilder(
    column: $table.isMine,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FeedPostsTableAnnotationComposer
    extends Composer<_$RecoveryDatabase, $FeedPostsTable> {
  $$FeedPostsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get authorAlias => $composableBuilder(
    column: $table.authorAlias,
    builder: (column) => column,
  );

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<String> get shapeJson =>
      $composableBuilder(column: $table.shapeJson, builder: (column) => column);

  GeneratedColumn<bool> get needsSupport => $composableBuilder(
    column: $table.needsSupport,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get flagCount =>
      $composableBuilder(column: $table.flagCount, builder: (column) => column);

  GeneratedColumn<int> get strengthCount => $composableBuilder(
    column: $table.strengthCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get proudCount => $composableBuilder(
    column: $table.proudCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get respectCount => $composableBuilder(
    column: $table.respectCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<bool> get isMine =>
      $composableBuilder(column: $table.isMine, builder: (column) => column);
}

class $$FeedPostsTableTableManager
    extends
        RootTableManager<
          _$RecoveryDatabase,
          $FeedPostsTable,
          FeedPost,
          $$FeedPostsTableFilterComposer,
          $$FeedPostsTableOrderingComposer,
          $$FeedPostsTableAnnotationComposer,
          $$FeedPostsTableCreateCompanionBuilder,
          $$FeedPostsTableUpdateCompanionBuilder,
          (
            FeedPost,
            BaseReferences<_$RecoveryDatabase, $FeedPostsTable, FeedPost>,
          ),
          FeedPost,
          PrefetchHooks Function()
        > {
  $$FeedPostsTableTableManager(_$RecoveryDatabase db, $FeedPostsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FeedPostsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FeedPostsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FeedPostsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> authorAlias = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<String?> shapeJson = const Value.absent(),
                Value<bool> needsSupport = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> flagCount = const Value.absent(),
                Value<int> strengthCount = const Value.absent(),
                Value<int> proudCount = const Value.absent(),
                Value<int> respectCount = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<bool> isMine = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FeedPostsCompanion(
                id: id,
                authorAlias: authorAlias,
                kind: kind,
                body: body,
                shapeJson: shapeJson,
                needsSupport: needsSupport,
                status: status,
                flagCount: flagCount,
                strengthCount: strengthCount,
                proudCount: proudCount,
                respectCount: respectCount,
                createdAt: createdAt,
                isMine: isMine,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String authorAlias,
                required String kind,
                required String body,
                Value<String?> shapeJson = const Value.absent(),
                Value<bool> needsSupport = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> flagCount = const Value.absent(),
                Value<int> strengthCount = const Value.absent(),
                Value<int> proudCount = const Value.absent(),
                Value<int> respectCount = const Value.absent(),
                required int createdAt,
                Value<bool> isMine = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FeedPostsCompanion.insert(
                id: id,
                authorAlias: authorAlias,
                kind: kind,
                body: body,
                shapeJson: shapeJson,
                needsSupport: needsSupport,
                status: status,
                flagCount: flagCount,
                strengthCount: strengthCount,
                proudCount: proudCount,
                respectCount: respectCount,
                createdAt: createdAt,
                isMine: isMine,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FeedPostsTableProcessedTableManager =
    ProcessedTableManager<
      _$RecoveryDatabase,
      $FeedPostsTable,
      FeedPost,
      $$FeedPostsTableFilterComposer,
      $$FeedPostsTableOrderingComposer,
      $$FeedPostsTableAnnotationComposer,
      $$FeedPostsTableCreateCompanionBuilder,
      $$FeedPostsTableUpdateCompanionBuilder,
      (FeedPost, BaseReferences<_$RecoveryDatabase, $FeedPostsTable, FeedPost>),
      FeedPost,
      PrefetchHooks Function()
    >;
typedef $$FellowshipSyncsTableCreateCompanionBuilder =
    FellowshipSyncsCompanion Function({
      required String id,
      required String peerAlias,
      required int timestamp,
      required int xpAwarded,
      Value<String?> peerKeyB64,
      Value<int> attested,
      Value<String?> role,
      Value<int> rowid,
    });
typedef $$FellowshipSyncsTableUpdateCompanionBuilder =
    FellowshipSyncsCompanion Function({
      Value<String> id,
      Value<String> peerAlias,
      Value<int> timestamp,
      Value<int> xpAwarded,
      Value<String?> peerKeyB64,
      Value<int> attested,
      Value<String?> role,
      Value<int> rowid,
    });

class $$FellowshipSyncsTableFilterComposer
    extends Composer<_$RecoveryDatabase, $FellowshipSyncsTable> {
  $$FellowshipSyncsTableFilterComposer({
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

  ColumnFilters<String> get peerAlias => $composableBuilder(
    column: $table.peerAlias,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get timestamp => $composableBuilder(
    column: $table.timestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get xpAwarded => $composableBuilder(
    column: $table.xpAwarded,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get peerKeyB64 => $composableBuilder(
    column: $table.peerKeyB64,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attested => $composableBuilder(
    column: $table.attested,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get role => $composableBuilder(
    column: $table.role,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FellowshipSyncsTableOrderingComposer
    extends Composer<_$RecoveryDatabase, $FellowshipSyncsTable> {
  $$FellowshipSyncsTableOrderingComposer({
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

  ColumnOrderings<String> get peerAlias => $composableBuilder(
    column: $table.peerAlias,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get timestamp => $composableBuilder(
    column: $table.timestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get xpAwarded => $composableBuilder(
    column: $table.xpAwarded,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get peerKeyB64 => $composableBuilder(
    column: $table.peerKeyB64,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attested => $composableBuilder(
    column: $table.attested,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get role => $composableBuilder(
    column: $table.role,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FellowshipSyncsTableAnnotationComposer
    extends Composer<_$RecoveryDatabase, $FellowshipSyncsTable> {
  $$FellowshipSyncsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get peerAlias =>
      $composableBuilder(column: $table.peerAlias, builder: (column) => column);

  GeneratedColumn<int> get timestamp =>
      $composableBuilder(column: $table.timestamp, builder: (column) => column);

  GeneratedColumn<int> get xpAwarded =>
      $composableBuilder(column: $table.xpAwarded, builder: (column) => column);

  GeneratedColumn<String> get peerKeyB64 => $composableBuilder(
    column: $table.peerKeyB64,
    builder: (column) => column,
  );

  GeneratedColumn<int> get attested =>
      $composableBuilder(column: $table.attested, builder: (column) => column);

  GeneratedColumn<String> get role =>
      $composableBuilder(column: $table.role, builder: (column) => column);
}

class $$FellowshipSyncsTableTableManager
    extends
        RootTableManager<
          _$RecoveryDatabase,
          $FellowshipSyncsTable,
          FellowshipSync,
          $$FellowshipSyncsTableFilterComposer,
          $$FellowshipSyncsTableOrderingComposer,
          $$FellowshipSyncsTableAnnotationComposer,
          $$FellowshipSyncsTableCreateCompanionBuilder,
          $$FellowshipSyncsTableUpdateCompanionBuilder,
          (
            FellowshipSync,
            BaseReferences<
              _$RecoveryDatabase,
              $FellowshipSyncsTable,
              FellowshipSync
            >,
          ),
          FellowshipSync,
          PrefetchHooks Function()
        > {
  $$FellowshipSyncsTableTableManager(
    _$RecoveryDatabase db,
    $FellowshipSyncsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FellowshipSyncsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FellowshipSyncsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FellowshipSyncsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> peerAlias = const Value.absent(),
                Value<int> timestamp = const Value.absent(),
                Value<int> xpAwarded = const Value.absent(),
                Value<String?> peerKeyB64 = const Value.absent(),
                Value<int> attested = const Value.absent(),
                Value<String?> role = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FellowshipSyncsCompanion(
                id: id,
                peerAlias: peerAlias,
                timestamp: timestamp,
                xpAwarded: xpAwarded,
                peerKeyB64: peerKeyB64,
                attested: attested,
                role: role,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String peerAlias,
                required int timestamp,
                required int xpAwarded,
                Value<String?> peerKeyB64 = const Value.absent(),
                Value<int> attested = const Value.absent(),
                Value<String?> role = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FellowshipSyncsCompanion.insert(
                id: id,
                peerAlias: peerAlias,
                timestamp: timestamp,
                xpAwarded: xpAwarded,
                peerKeyB64: peerKeyB64,
                attested: attested,
                role: role,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FellowshipSyncsTableProcessedTableManager =
    ProcessedTableManager<
      _$RecoveryDatabase,
      $FellowshipSyncsTable,
      FellowshipSync,
      $$FellowshipSyncsTableFilterComposer,
      $$FellowshipSyncsTableOrderingComposer,
      $$FellowshipSyncsTableAnnotationComposer,
      $$FellowshipSyncsTableCreateCompanionBuilder,
      $$FellowshipSyncsTableUpdateCompanionBuilder,
      (
        FellowshipSync,
        BaseReferences<
          _$RecoveryDatabase,
          $FellowshipSyncsTable,
          FellowshipSync
        >,
      ),
      FellowshipSync,
      PrefetchHooks Function()
    >;
typedef $$ActiveRaidsTableCreateCompanionBuilder =
    ActiveRaidsCompanion Function({
      required String id,
      required String bossName,
      required int maxHp,
      required int currentHp,
      required int endTime,
      required int userContribution,
      Value<int> rowid,
    });
typedef $$ActiveRaidsTableUpdateCompanionBuilder =
    ActiveRaidsCompanion Function({
      Value<String> id,
      Value<String> bossName,
      Value<int> maxHp,
      Value<int> currentHp,
      Value<int> endTime,
      Value<int> userContribution,
      Value<int> rowid,
    });

class $$ActiveRaidsTableFilterComposer
    extends Composer<_$RecoveryDatabase, $ActiveRaidsTable> {
  $$ActiveRaidsTableFilterComposer({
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

  ColumnFilters<String> get bossName => $composableBuilder(
    column: $table.bossName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get maxHp => $composableBuilder(
    column: $table.maxHp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get currentHp => $composableBuilder(
    column: $table.currentHp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get endTime => $composableBuilder(
    column: $table.endTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get userContribution => $composableBuilder(
    column: $table.userContribution,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ActiveRaidsTableOrderingComposer
    extends Composer<_$RecoveryDatabase, $ActiveRaidsTable> {
  $$ActiveRaidsTableOrderingComposer({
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

  ColumnOrderings<String> get bossName => $composableBuilder(
    column: $table.bossName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get maxHp => $composableBuilder(
    column: $table.maxHp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get currentHp => $composableBuilder(
    column: $table.currentHp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get endTime => $composableBuilder(
    column: $table.endTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get userContribution => $composableBuilder(
    column: $table.userContribution,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ActiveRaidsTableAnnotationComposer
    extends Composer<_$RecoveryDatabase, $ActiveRaidsTable> {
  $$ActiveRaidsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get bossName =>
      $composableBuilder(column: $table.bossName, builder: (column) => column);

  GeneratedColumn<int> get maxHp =>
      $composableBuilder(column: $table.maxHp, builder: (column) => column);

  GeneratedColumn<int> get currentHp =>
      $composableBuilder(column: $table.currentHp, builder: (column) => column);

  GeneratedColumn<int> get endTime =>
      $composableBuilder(column: $table.endTime, builder: (column) => column);

  GeneratedColumn<int> get userContribution => $composableBuilder(
    column: $table.userContribution,
    builder: (column) => column,
  );
}

class $$ActiveRaidsTableTableManager
    extends
        RootTableManager<
          _$RecoveryDatabase,
          $ActiveRaidsTable,
          ActiveRaid,
          $$ActiveRaidsTableFilterComposer,
          $$ActiveRaidsTableOrderingComposer,
          $$ActiveRaidsTableAnnotationComposer,
          $$ActiveRaidsTableCreateCompanionBuilder,
          $$ActiveRaidsTableUpdateCompanionBuilder,
          (
            ActiveRaid,
            BaseReferences<_$RecoveryDatabase, $ActiveRaidsTable, ActiveRaid>,
          ),
          ActiveRaid,
          PrefetchHooks Function()
        > {
  $$ActiveRaidsTableTableManager(_$RecoveryDatabase db, $ActiveRaidsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ActiveRaidsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ActiveRaidsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ActiveRaidsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> bossName = const Value.absent(),
                Value<int> maxHp = const Value.absent(),
                Value<int> currentHp = const Value.absent(),
                Value<int> endTime = const Value.absent(),
                Value<int> userContribution = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ActiveRaidsCompanion(
                id: id,
                bossName: bossName,
                maxHp: maxHp,
                currentHp: currentHp,
                endTime: endTime,
                userContribution: userContribution,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String bossName,
                required int maxHp,
                required int currentHp,
                required int endTime,
                required int userContribution,
                Value<int> rowid = const Value.absent(),
              }) => ActiveRaidsCompanion.insert(
                id: id,
                bossName: bossName,
                maxHp: maxHp,
                currentHp: currentHp,
                endTime: endTime,
                userContribution: userContribution,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ActiveRaidsTableProcessedTableManager =
    ProcessedTableManager<
      _$RecoveryDatabase,
      $ActiveRaidsTable,
      ActiveRaid,
      $$ActiveRaidsTableFilterComposer,
      $$ActiveRaidsTableOrderingComposer,
      $$ActiveRaidsTableAnnotationComposer,
      $$ActiveRaidsTableCreateCompanionBuilder,
      $$ActiveRaidsTableUpdateCompanionBuilder,
      (
        ActiveRaid,
        BaseReferences<_$RecoveryDatabase, $ActiveRaidsTable, ActiveRaid>,
      ),
      ActiveRaid,
      PrefetchHooks Function()
    >;
typedef $$RecoveryActionsTableCreateCompanionBuilder =
    RecoveryActionsCompanion Function({
      required String eventId,
      required String actionType,
      required int createdAtUtcMs,
      required String origin,
      required String proofTier,
      Value<bool> synthetic,
      Value<String?> redactedMetaJson,
      Value<int> schemaVersion,
      Value<int> rowid,
    });
typedef $$RecoveryActionsTableUpdateCompanionBuilder =
    RecoveryActionsCompanion Function({
      Value<String> eventId,
      Value<String> actionType,
      Value<int> createdAtUtcMs,
      Value<String> origin,
      Value<String> proofTier,
      Value<bool> synthetic,
      Value<String?> redactedMetaJson,
      Value<int> schemaVersion,
      Value<int> rowid,
    });

class $$RecoveryActionsTableFilterComposer
    extends Composer<_$RecoveryDatabase, $RecoveryActionsTable> {
  $$RecoveryActionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get eventId => $composableBuilder(
    column: $table.eventId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get actionType => $composableBuilder(
    column: $table.actionType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtUtcMs => $composableBuilder(
    column: $table.createdAtUtcMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get proofTier => $composableBuilder(
    column: $table.proofTier,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get synthetic => $composableBuilder(
    column: $table.synthetic,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get redactedMetaJson => $composableBuilder(
    column: $table.redactedMetaJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get schemaVersion => $composableBuilder(
    column: $table.schemaVersion,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RecoveryActionsTableOrderingComposer
    extends Composer<_$RecoveryDatabase, $RecoveryActionsTable> {
  $$RecoveryActionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get eventId => $composableBuilder(
    column: $table.eventId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get actionType => $composableBuilder(
    column: $table.actionType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtUtcMs => $composableBuilder(
    column: $table.createdAtUtcMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get proofTier => $composableBuilder(
    column: $table.proofTier,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get synthetic => $composableBuilder(
    column: $table.synthetic,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get redactedMetaJson => $composableBuilder(
    column: $table.redactedMetaJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get schemaVersion => $composableBuilder(
    column: $table.schemaVersion,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RecoveryActionsTableAnnotationComposer
    extends Composer<_$RecoveryDatabase, $RecoveryActionsTable> {
  $$RecoveryActionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get eventId =>
      $composableBuilder(column: $table.eventId, builder: (column) => column);

  GeneratedColumn<String> get actionType => $composableBuilder(
    column: $table.actionType,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAtUtcMs => $composableBuilder(
    column: $table.createdAtUtcMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get origin =>
      $composableBuilder(column: $table.origin, builder: (column) => column);

  GeneratedColumn<String> get proofTier =>
      $composableBuilder(column: $table.proofTier, builder: (column) => column);

  GeneratedColumn<bool> get synthetic =>
      $composableBuilder(column: $table.synthetic, builder: (column) => column);

  GeneratedColumn<String> get redactedMetaJson => $composableBuilder(
    column: $table.redactedMetaJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get schemaVersion => $composableBuilder(
    column: $table.schemaVersion,
    builder: (column) => column,
  );
}

class $$RecoveryActionsTableTableManager
    extends
        RootTableManager<
          _$RecoveryDatabase,
          $RecoveryActionsTable,
          RecoveryActionRow,
          $$RecoveryActionsTableFilterComposer,
          $$RecoveryActionsTableOrderingComposer,
          $$RecoveryActionsTableAnnotationComposer,
          $$RecoveryActionsTableCreateCompanionBuilder,
          $$RecoveryActionsTableUpdateCompanionBuilder,
          (
            RecoveryActionRow,
            BaseReferences<
              _$RecoveryDatabase,
              $RecoveryActionsTable,
              RecoveryActionRow
            >,
          ),
          RecoveryActionRow,
          PrefetchHooks Function()
        > {
  $$RecoveryActionsTableTableManager(
    _$RecoveryDatabase db,
    $RecoveryActionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RecoveryActionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RecoveryActionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RecoveryActionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> eventId = const Value.absent(),
                Value<String> actionType = const Value.absent(),
                Value<int> createdAtUtcMs = const Value.absent(),
                Value<String> origin = const Value.absent(),
                Value<String> proofTier = const Value.absent(),
                Value<bool> synthetic = const Value.absent(),
                Value<String?> redactedMetaJson = const Value.absent(),
                Value<int> schemaVersion = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RecoveryActionsCompanion(
                eventId: eventId,
                actionType: actionType,
                createdAtUtcMs: createdAtUtcMs,
                origin: origin,
                proofTier: proofTier,
                synthetic: synthetic,
                redactedMetaJson: redactedMetaJson,
                schemaVersion: schemaVersion,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String eventId,
                required String actionType,
                required int createdAtUtcMs,
                required String origin,
                required String proofTier,
                Value<bool> synthetic = const Value.absent(),
                Value<String?> redactedMetaJson = const Value.absent(),
                Value<int> schemaVersion = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RecoveryActionsCompanion.insert(
                eventId: eventId,
                actionType: actionType,
                createdAtUtcMs: createdAtUtcMs,
                origin: origin,
                proofTier: proofTier,
                synthetic: synthetic,
                redactedMetaJson: redactedMetaJson,
                schemaVersion: schemaVersion,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RecoveryActionsTableProcessedTableManager =
    ProcessedTableManager<
      _$RecoveryDatabase,
      $RecoveryActionsTable,
      RecoveryActionRow,
      $$RecoveryActionsTableFilterComposer,
      $$RecoveryActionsTableOrderingComposer,
      $$RecoveryActionsTableAnnotationComposer,
      $$RecoveryActionsTableCreateCompanionBuilder,
      $$RecoveryActionsTableUpdateCompanionBuilder,
      (
        RecoveryActionRow,
        BaseReferences<
          _$RecoveryDatabase,
          $RecoveryActionsTable,
          RecoveryActionRow
        >,
      ),
      RecoveryActionRow,
      PrefetchHooks Function()
    >;
typedef $$RewardReceiptsTableCreateCompanionBuilder =
    RewardReceiptsCompanion Function({
      required String eventId,
      required int xp,
      required int sparks,
      required String status,
      Value<int> policyVersion,
      required int awardedAt,
      Value<int> rowid,
    });
typedef $$RewardReceiptsTableUpdateCompanionBuilder =
    RewardReceiptsCompanion Function({
      Value<String> eventId,
      Value<int> xp,
      Value<int> sparks,
      Value<String> status,
      Value<int> policyVersion,
      Value<int> awardedAt,
      Value<int> rowid,
    });

class $$RewardReceiptsTableFilterComposer
    extends Composer<_$RecoveryDatabase, $RewardReceiptsTable> {
  $$RewardReceiptsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get eventId => $composableBuilder(
    column: $table.eventId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get xp => $composableBuilder(
    column: $table.xp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sparks => $composableBuilder(
    column: $table.sparks,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get policyVersion => $composableBuilder(
    column: $table.policyVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get awardedAt => $composableBuilder(
    column: $table.awardedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RewardReceiptsTableOrderingComposer
    extends Composer<_$RecoveryDatabase, $RewardReceiptsTable> {
  $$RewardReceiptsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get eventId => $composableBuilder(
    column: $table.eventId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get xp => $composableBuilder(
    column: $table.xp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sparks => $composableBuilder(
    column: $table.sparks,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get policyVersion => $composableBuilder(
    column: $table.policyVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get awardedAt => $composableBuilder(
    column: $table.awardedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RewardReceiptsTableAnnotationComposer
    extends Composer<_$RecoveryDatabase, $RewardReceiptsTable> {
  $$RewardReceiptsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get eventId =>
      $composableBuilder(column: $table.eventId, builder: (column) => column);

  GeneratedColumn<int> get xp =>
      $composableBuilder(column: $table.xp, builder: (column) => column);

  GeneratedColumn<int> get sparks =>
      $composableBuilder(column: $table.sparks, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get policyVersion => $composableBuilder(
    column: $table.policyVersion,
    builder: (column) => column,
  );

  GeneratedColumn<int> get awardedAt =>
      $composableBuilder(column: $table.awardedAt, builder: (column) => column);
}

class $$RewardReceiptsTableTableManager
    extends
        RootTableManager<
          _$RecoveryDatabase,
          $RewardReceiptsTable,
          RewardReceiptRow,
          $$RewardReceiptsTableFilterComposer,
          $$RewardReceiptsTableOrderingComposer,
          $$RewardReceiptsTableAnnotationComposer,
          $$RewardReceiptsTableCreateCompanionBuilder,
          $$RewardReceiptsTableUpdateCompanionBuilder,
          (
            RewardReceiptRow,
            BaseReferences<
              _$RecoveryDatabase,
              $RewardReceiptsTable,
              RewardReceiptRow
            >,
          ),
          RewardReceiptRow,
          PrefetchHooks Function()
        > {
  $$RewardReceiptsTableTableManager(
    _$RecoveryDatabase db,
    $RewardReceiptsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RewardReceiptsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RewardReceiptsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RewardReceiptsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> eventId = const Value.absent(),
                Value<int> xp = const Value.absent(),
                Value<int> sparks = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> policyVersion = const Value.absent(),
                Value<int> awardedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RewardReceiptsCompanion(
                eventId: eventId,
                xp: xp,
                sparks: sparks,
                status: status,
                policyVersion: policyVersion,
                awardedAt: awardedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String eventId,
                required int xp,
                required int sparks,
                required String status,
                Value<int> policyVersion = const Value.absent(),
                required int awardedAt,
                Value<int> rowid = const Value.absent(),
              }) => RewardReceiptsCompanion.insert(
                eventId: eventId,
                xp: xp,
                sparks: sparks,
                status: status,
                policyVersion: policyVersion,
                awardedAt: awardedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RewardReceiptsTableProcessedTableManager =
    ProcessedTableManager<
      _$RecoveryDatabase,
      $RewardReceiptsTable,
      RewardReceiptRow,
      $$RewardReceiptsTableFilterComposer,
      $$RewardReceiptsTableOrderingComposer,
      $$RewardReceiptsTableAnnotationComposer,
      $$RewardReceiptsTableCreateCompanionBuilder,
      $$RewardReceiptsTableUpdateCompanionBuilder,
      (
        RewardReceiptRow,
        BaseReferences<
          _$RecoveryDatabase,
          $RewardReceiptsTable,
          RewardReceiptRow
        >,
      ),
      RewardReceiptRow,
      PrefetchHooks Function()
    >;
typedef $$RaidDamageReceiptsTableCreateCompanionBuilder =
    RaidDamageReceiptsCompanion Function({
      required String raidId,
      required String eventId,
      required int damage,
      required int appliedAt,
      Value<int> rowid,
    });
typedef $$RaidDamageReceiptsTableUpdateCompanionBuilder =
    RaidDamageReceiptsCompanion Function({
      Value<String> raidId,
      Value<String> eventId,
      Value<int> damage,
      Value<int> appliedAt,
      Value<int> rowid,
    });

class $$RaidDamageReceiptsTableFilterComposer
    extends Composer<_$RecoveryDatabase, $RaidDamageReceiptsTable> {
  $$RaidDamageReceiptsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get raidId => $composableBuilder(
    column: $table.raidId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get eventId => $composableBuilder(
    column: $table.eventId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get damage => $composableBuilder(
    column: $table.damage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get appliedAt => $composableBuilder(
    column: $table.appliedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RaidDamageReceiptsTableOrderingComposer
    extends Composer<_$RecoveryDatabase, $RaidDamageReceiptsTable> {
  $$RaidDamageReceiptsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get raidId => $composableBuilder(
    column: $table.raidId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get eventId => $composableBuilder(
    column: $table.eventId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get damage => $composableBuilder(
    column: $table.damage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get appliedAt => $composableBuilder(
    column: $table.appliedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RaidDamageReceiptsTableAnnotationComposer
    extends Composer<_$RecoveryDatabase, $RaidDamageReceiptsTable> {
  $$RaidDamageReceiptsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get raidId =>
      $composableBuilder(column: $table.raidId, builder: (column) => column);

  GeneratedColumn<String> get eventId =>
      $composableBuilder(column: $table.eventId, builder: (column) => column);

  GeneratedColumn<int> get damage =>
      $composableBuilder(column: $table.damage, builder: (column) => column);

  GeneratedColumn<int> get appliedAt =>
      $composableBuilder(column: $table.appliedAt, builder: (column) => column);
}

class $$RaidDamageReceiptsTableTableManager
    extends
        RootTableManager<
          _$RecoveryDatabase,
          $RaidDamageReceiptsTable,
          RaidDamageReceiptRow,
          $$RaidDamageReceiptsTableFilterComposer,
          $$RaidDamageReceiptsTableOrderingComposer,
          $$RaidDamageReceiptsTableAnnotationComposer,
          $$RaidDamageReceiptsTableCreateCompanionBuilder,
          $$RaidDamageReceiptsTableUpdateCompanionBuilder,
          (
            RaidDamageReceiptRow,
            BaseReferences<
              _$RecoveryDatabase,
              $RaidDamageReceiptsTable,
              RaidDamageReceiptRow
            >,
          ),
          RaidDamageReceiptRow,
          PrefetchHooks Function()
        > {
  $$RaidDamageReceiptsTableTableManager(
    _$RecoveryDatabase db,
    $RaidDamageReceiptsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RaidDamageReceiptsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RaidDamageReceiptsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RaidDamageReceiptsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> raidId = const Value.absent(),
                Value<String> eventId = const Value.absent(),
                Value<int> damage = const Value.absent(),
                Value<int> appliedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RaidDamageReceiptsCompanion(
                raidId: raidId,
                eventId: eventId,
                damage: damage,
                appliedAt: appliedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String raidId,
                required String eventId,
                required int damage,
                required int appliedAt,
                Value<int> rowid = const Value.absent(),
              }) => RaidDamageReceiptsCompanion.insert(
                raidId: raidId,
                eventId: eventId,
                damage: damage,
                appliedAt: appliedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RaidDamageReceiptsTableProcessedTableManager =
    ProcessedTableManager<
      _$RecoveryDatabase,
      $RaidDamageReceiptsTable,
      RaidDamageReceiptRow,
      $$RaidDamageReceiptsTableFilterComposer,
      $$RaidDamageReceiptsTableOrderingComposer,
      $$RaidDamageReceiptsTableAnnotationComposer,
      $$RaidDamageReceiptsTableCreateCompanionBuilder,
      $$RaidDamageReceiptsTableUpdateCompanionBuilder,
      (
        RaidDamageReceiptRow,
        BaseReferences<
          _$RecoveryDatabase,
          $RaidDamageReceiptsTable,
          RaidDamageReceiptRow
        >,
      ),
      RaidDamageReceiptRow,
      PrefetchHooks Function()
    >;
typedef $$RaidVictoryReceiptsTableCreateCompanionBuilder =
    RaidVictoryReceiptsCompanion Function({
      required String raidId,
      required int victoryXp,
      required int awardedAt,
      Value<int> rowid,
    });
typedef $$RaidVictoryReceiptsTableUpdateCompanionBuilder =
    RaidVictoryReceiptsCompanion Function({
      Value<String> raidId,
      Value<int> victoryXp,
      Value<int> awardedAt,
      Value<int> rowid,
    });

class $$RaidVictoryReceiptsTableFilterComposer
    extends Composer<_$RecoveryDatabase, $RaidVictoryReceiptsTable> {
  $$RaidVictoryReceiptsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get raidId => $composableBuilder(
    column: $table.raidId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get victoryXp => $composableBuilder(
    column: $table.victoryXp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get awardedAt => $composableBuilder(
    column: $table.awardedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RaidVictoryReceiptsTableOrderingComposer
    extends Composer<_$RecoveryDatabase, $RaidVictoryReceiptsTable> {
  $$RaidVictoryReceiptsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get raidId => $composableBuilder(
    column: $table.raidId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get victoryXp => $composableBuilder(
    column: $table.victoryXp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get awardedAt => $composableBuilder(
    column: $table.awardedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RaidVictoryReceiptsTableAnnotationComposer
    extends Composer<_$RecoveryDatabase, $RaidVictoryReceiptsTable> {
  $$RaidVictoryReceiptsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get raidId =>
      $composableBuilder(column: $table.raidId, builder: (column) => column);

  GeneratedColumn<int> get victoryXp =>
      $composableBuilder(column: $table.victoryXp, builder: (column) => column);

  GeneratedColumn<int> get awardedAt =>
      $composableBuilder(column: $table.awardedAt, builder: (column) => column);
}

class $$RaidVictoryReceiptsTableTableManager
    extends
        RootTableManager<
          _$RecoveryDatabase,
          $RaidVictoryReceiptsTable,
          RaidVictoryReceiptRow,
          $$RaidVictoryReceiptsTableFilterComposer,
          $$RaidVictoryReceiptsTableOrderingComposer,
          $$RaidVictoryReceiptsTableAnnotationComposer,
          $$RaidVictoryReceiptsTableCreateCompanionBuilder,
          $$RaidVictoryReceiptsTableUpdateCompanionBuilder,
          (
            RaidVictoryReceiptRow,
            BaseReferences<
              _$RecoveryDatabase,
              $RaidVictoryReceiptsTable,
              RaidVictoryReceiptRow
            >,
          ),
          RaidVictoryReceiptRow,
          PrefetchHooks Function()
        > {
  $$RaidVictoryReceiptsTableTableManager(
    _$RecoveryDatabase db,
    $RaidVictoryReceiptsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RaidVictoryReceiptsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RaidVictoryReceiptsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$RaidVictoryReceiptsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> raidId = const Value.absent(),
                Value<int> victoryXp = const Value.absent(),
                Value<int> awardedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RaidVictoryReceiptsCompanion(
                raidId: raidId,
                victoryXp: victoryXp,
                awardedAt: awardedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String raidId,
                required int victoryXp,
                required int awardedAt,
                Value<int> rowid = const Value.absent(),
              }) => RaidVictoryReceiptsCompanion.insert(
                raidId: raidId,
                victoryXp: victoryXp,
                awardedAt: awardedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RaidVictoryReceiptsTableProcessedTableManager =
    ProcessedTableManager<
      _$RecoveryDatabase,
      $RaidVictoryReceiptsTable,
      RaidVictoryReceiptRow,
      $$RaidVictoryReceiptsTableFilterComposer,
      $$RaidVictoryReceiptsTableOrderingComposer,
      $$RaidVictoryReceiptsTableAnnotationComposer,
      $$RaidVictoryReceiptsTableCreateCompanionBuilder,
      $$RaidVictoryReceiptsTableUpdateCompanionBuilder,
      (
        RaidVictoryReceiptRow,
        BaseReferences<
          _$RecoveryDatabase,
          $RaidVictoryReceiptsTable,
          RaidVictoryReceiptRow
        >,
      ),
      RaidVictoryReceiptRow,
      PrefetchHooks Function()
    >;
typedef $$CircleOutboxEntriesTableCreateCompanionBuilder =
    CircleOutboxEntriesCompanion Function({
      required String outboxId,
      required String eventType,
      required String payloadJson,
      required String status,
      required int createdAtUtcMs,
      Value<int?> lastAttemptUtcMs,
      Value<String?> errorMessage,
      Value<int> attemptCount,
      Value<int> rowid,
    });
typedef $$CircleOutboxEntriesTableUpdateCompanionBuilder =
    CircleOutboxEntriesCompanion Function({
      Value<String> outboxId,
      Value<String> eventType,
      Value<String> payloadJson,
      Value<String> status,
      Value<int> createdAtUtcMs,
      Value<int?> lastAttemptUtcMs,
      Value<String?> errorMessage,
      Value<int> attemptCount,
      Value<int> rowid,
    });

class $$CircleOutboxEntriesTableFilterComposer
    extends Composer<_$RecoveryDatabase, $CircleOutboxEntriesTable> {
  $$CircleOutboxEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get outboxId => $composableBuilder(
    column: $table.outboxId,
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

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtUtcMs => $composableBuilder(
    column: $table.createdAtUtcMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastAttemptUtcMs => $composableBuilder(
    column: $table.lastAttemptUtcMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get errorMessage => $composableBuilder(
    column: $table.errorMessage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attemptCount => $composableBuilder(
    column: $table.attemptCount,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CircleOutboxEntriesTableOrderingComposer
    extends Composer<_$RecoveryDatabase, $CircleOutboxEntriesTable> {
  $$CircleOutboxEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get outboxId => $composableBuilder(
    column: $table.outboxId,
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

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtUtcMs => $composableBuilder(
    column: $table.createdAtUtcMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastAttemptUtcMs => $composableBuilder(
    column: $table.lastAttemptUtcMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get errorMessage => $composableBuilder(
    column: $table.errorMessage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attemptCount => $composableBuilder(
    column: $table.attemptCount,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CircleOutboxEntriesTableAnnotationComposer
    extends Composer<_$RecoveryDatabase, $CircleOutboxEntriesTable> {
  $$CircleOutboxEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get outboxId =>
      $composableBuilder(column: $table.outboxId, builder: (column) => column);

  GeneratedColumn<String> get eventType =>
      $composableBuilder(column: $table.eventType, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get createdAtUtcMs => $composableBuilder(
    column: $table.createdAtUtcMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastAttemptUtcMs => $composableBuilder(
    column: $table.lastAttemptUtcMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get errorMessage => $composableBuilder(
    column: $table.errorMessage,
    builder: (column) => column,
  );

  GeneratedColumn<int> get attemptCount => $composableBuilder(
    column: $table.attemptCount,
    builder: (column) => column,
  );
}

class $$CircleOutboxEntriesTableTableManager
    extends
        RootTableManager<
          _$RecoveryDatabase,
          $CircleOutboxEntriesTable,
          CircleOutboxEntry,
          $$CircleOutboxEntriesTableFilterComposer,
          $$CircleOutboxEntriesTableOrderingComposer,
          $$CircleOutboxEntriesTableAnnotationComposer,
          $$CircleOutboxEntriesTableCreateCompanionBuilder,
          $$CircleOutboxEntriesTableUpdateCompanionBuilder,
          (
            CircleOutboxEntry,
            BaseReferences<
              _$RecoveryDatabase,
              $CircleOutboxEntriesTable,
              CircleOutboxEntry
            >,
          ),
          CircleOutboxEntry,
          PrefetchHooks Function()
        > {
  $$CircleOutboxEntriesTableTableManager(
    _$RecoveryDatabase db,
    $CircleOutboxEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CircleOutboxEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CircleOutboxEntriesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$CircleOutboxEntriesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> outboxId = const Value.absent(),
                Value<String> eventType = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> createdAtUtcMs = const Value.absent(),
                Value<int?> lastAttemptUtcMs = const Value.absent(),
                Value<String?> errorMessage = const Value.absent(),
                Value<int> attemptCount = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CircleOutboxEntriesCompanion(
                outboxId: outboxId,
                eventType: eventType,
                payloadJson: payloadJson,
                status: status,
                createdAtUtcMs: createdAtUtcMs,
                lastAttemptUtcMs: lastAttemptUtcMs,
                errorMessage: errorMessage,
                attemptCount: attemptCount,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String outboxId,
                required String eventType,
                required String payloadJson,
                required String status,
                required int createdAtUtcMs,
                Value<int?> lastAttemptUtcMs = const Value.absent(),
                Value<String?> errorMessage = const Value.absent(),
                Value<int> attemptCount = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CircleOutboxEntriesCompanion.insert(
                outboxId: outboxId,
                eventType: eventType,
                payloadJson: payloadJson,
                status: status,
                createdAtUtcMs: createdAtUtcMs,
                lastAttemptUtcMs: lastAttemptUtcMs,
                errorMessage: errorMessage,
                attemptCount: attemptCount,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CircleOutboxEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$RecoveryDatabase,
      $CircleOutboxEntriesTable,
      CircleOutboxEntry,
      $$CircleOutboxEntriesTableFilterComposer,
      $$CircleOutboxEntriesTableOrderingComposer,
      $$CircleOutboxEntriesTableAnnotationComposer,
      $$CircleOutboxEntriesTableCreateCompanionBuilder,
      $$CircleOutboxEntriesTableUpdateCompanionBuilder,
      (
        CircleOutboxEntry,
        BaseReferences<
          _$RecoveryDatabase,
          $CircleOutboxEntriesTable,
          CircleOutboxEntry
        >,
      ),
      CircleOutboxEntry,
      PrefetchHooks Function()
    >;
typedef $$CravingLogsTableCreateCompanionBuilder =
    CravingLogsCompanion Function({
      required String id,
      required int createdAtUtcMs,
      Value<String> substance,
      required int intensityBefore,
      Value<int?> intensityAfter,
      Value<String> haltFlagsJson,
      Value<String> copingTool,
      Value<int> surfSeconds,
      Value<String> noteEncrypted,
      Value<int> rowid,
    });
typedef $$CravingLogsTableUpdateCompanionBuilder =
    CravingLogsCompanion Function({
      Value<String> id,
      Value<int> createdAtUtcMs,
      Value<String> substance,
      Value<int> intensityBefore,
      Value<int?> intensityAfter,
      Value<String> haltFlagsJson,
      Value<String> copingTool,
      Value<int> surfSeconds,
      Value<String> noteEncrypted,
      Value<int> rowid,
    });

class $$CravingLogsTableFilterComposer
    extends Composer<_$RecoveryDatabase, $CravingLogsTable> {
  $$CravingLogsTableFilterComposer({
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

  ColumnFilters<int> get createdAtUtcMs => $composableBuilder(
    column: $table.createdAtUtcMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get substance => $composableBuilder(
    column: $table.substance,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get intensityBefore => $composableBuilder(
    column: $table.intensityBefore,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get intensityAfter => $composableBuilder(
    column: $table.intensityAfter,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get haltFlagsJson => $composableBuilder(
    column: $table.haltFlagsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get copingTool => $composableBuilder(
    column: $table.copingTool,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get surfSeconds => $composableBuilder(
    column: $table.surfSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get noteEncrypted => $composableBuilder(
    column: $table.noteEncrypted,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CravingLogsTableOrderingComposer
    extends Composer<_$RecoveryDatabase, $CravingLogsTable> {
  $$CravingLogsTableOrderingComposer({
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

  ColumnOrderings<int> get createdAtUtcMs => $composableBuilder(
    column: $table.createdAtUtcMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get substance => $composableBuilder(
    column: $table.substance,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get intensityBefore => $composableBuilder(
    column: $table.intensityBefore,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get intensityAfter => $composableBuilder(
    column: $table.intensityAfter,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get haltFlagsJson => $composableBuilder(
    column: $table.haltFlagsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get copingTool => $composableBuilder(
    column: $table.copingTool,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get surfSeconds => $composableBuilder(
    column: $table.surfSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get noteEncrypted => $composableBuilder(
    column: $table.noteEncrypted,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CravingLogsTableAnnotationComposer
    extends Composer<_$RecoveryDatabase, $CravingLogsTable> {
  $$CravingLogsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get createdAtUtcMs => $composableBuilder(
    column: $table.createdAtUtcMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get substance =>
      $composableBuilder(column: $table.substance, builder: (column) => column);

  GeneratedColumn<int> get intensityBefore => $composableBuilder(
    column: $table.intensityBefore,
    builder: (column) => column,
  );

  GeneratedColumn<int> get intensityAfter => $composableBuilder(
    column: $table.intensityAfter,
    builder: (column) => column,
  );

  GeneratedColumn<String> get haltFlagsJson => $composableBuilder(
    column: $table.haltFlagsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get copingTool => $composableBuilder(
    column: $table.copingTool,
    builder: (column) => column,
  );

  GeneratedColumn<int> get surfSeconds => $composableBuilder(
    column: $table.surfSeconds,
    builder: (column) => column,
  );

  GeneratedColumn<String> get noteEncrypted => $composableBuilder(
    column: $table.noteEncrypted,
    builder: (column) => column,
  );
}

class $$CravingLogsTableTableManager
    extends
        RootTableManager<
          _$RecoveryDatabase,
          $CravingLogsTable,
          CravingLogRow,
          $$CravingLogsTableFilterComposer,
          $$CravingLogsTableOrderingComposer,
          $$CravingLogsTableAnnotationComposer,
          $$CravingLogsTableCreateCompanionBuilder,
          $$CravingLogsTableUpdateCompanionBuilder,
          (
            CravingLogRow,
            BaseReferences<
              _$RecoveryDatabase,
              $CravingLogsTable,
              CravingLogRow
            >,
          ),
          CravingLogRow,
          PrefetchHooks Function()
        > {
  $$CravingLogsTableTableManager(_$RecoveryDatabase db, $CravingLogsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CravingLogsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CravingLogsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CravingLogsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int> createdAtUtcMs = const Value.absent(),
                Value<String> substance = const Value.absent(),
                Value<int> intensityBefore = const Value.absent(),
                Value<int?> intensityAfter = const Value.absent(),
                Value<String> haltFlagsJson = const Value.absent(),
                Value<String> copingTool = const Value.absent(),
                Value<int> surfSeconds = const Value.absent(),
                Value<String> noteEncrypted = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CravingLogsCompanion(
                id: id,
                createdAtUtcMs: createdAtUtcMs,
                substance: substance,
                intensityBefore: intensityBefore,
                intensityAfter: intensityAfter,
                haltFlagsJson: haltFlagsJson,
                copingTool: copingTool,
                surfSeconds: surfSeconds,
                noteEncrypted: noteEncrypted,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required int createdAtUtcMs,
                Value<String> substance = const Value.absent(),
                required int intensityBefore,
                Value<int?> intensityAfter = const Value.absent(),
                Value<String> haltFlagsJson = const Value.absent(),
                Value<String> copingTool = const Value.absent(),
                Value<int> surfSeconds = const Value.absent(),
                Value<String> noteEncrypted = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CravingLogsCompanion.insert(
                id: id,
                createdAtUtcMs: createdAtUtcMs,
                substance: substance,
                intensityBefore: intensityBefore,
                intensityAfter: intensityAfter,
                haltFlagsJson: haltFlagsJson,
                copingTool: copingTool,
                surfSeconds: surfSeconds,
                noteEncrypted: noteEncrypted,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CravingLogsTableProcessedTableManager =
    ProcessedTableManager<
      _$RecoveryDatabase,
      $CravingLogsTable,
      CravingLogRow,
      $$CravingLogsTableFilterComposer,
      $$CravingLogsTableOrderingComposer,
      $$CravingLogsTableAnnotationComposer,
      $$CravingLogsTableCreateCompanionBuilder,
      $$CravingLogsTableUpdateCompanionBuilder,
      (
        CravingLogRow,
        BaseReferences<_$RecoveryDatabase, $CravingLogsTable, CravingLogRow>,
      ),
      CravingLogRow,
      PrefetchHooks Function()
    >;
typedef $$CounterLapsesTableCreateCompanionBuilder =
    CounterLapsesCompanion Function({
      required String id,
      required String counterId,
      required String label,
      required int priorStartMs,
      required int lapseMs,
      required int priorDays,
      Value<String> haltFlagsJson,
      Value<String> noteEncrypted,
      Value<int> rowid,
    });
typedef $$CounterLapsesTableUpdateCompanionBuilder =
    CounterLapsesCompanion Function({
      Value<String> id,
      Value<String> counterId,
      Value<String> label,
      Value<int> priorStartMs,
      Value<int> lapseMs,
      Value<int> priorDays,
      Value<String> haltFlagsJson,
      Value<String> noteEncrypted,
      Value<int> rowid,
    });

class $$CounterLapsesTableFilterComposer
    extends Composer<_$RecoveryDatabase, $CounterLapsesTable> {
  $$CounterLapsesTableFilterComposer({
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

  ColumnFilters<String> get counterId => $composableBuilder(
    column: $table.counterId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get priorStartMs => $composableBuilder(
    column: $table.priorStartMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lapseMs => $composableBuilder(
    column: $table.lapseMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get priorDays => $composableBuilder(
    column: $table.priorDays,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get haltFlagsJson => $composableBuilder(
    column: $table.haltFlagsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get noteEncrypted => $composableBuilder(
    column: $table.noteEncrypted,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CounterLapsesTableOrderingComposer
    extends Composer<_$RecoveryDatabase, $CounterLapsesTable> {
  $$CounterLapsesTableOrderingComposer({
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

  ColumnOrderings<String> get counterId => $composableBuilder(
    column: $table.counterId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get priorStartMs => $composableBuilder(
    column: $table.priorStartMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lapseMs => $composableBuilder(
    column: $table.lapseMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get priorDays => $composableBuilder(
    column: $table.priorDays,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get haltFlagsJson => $composableBuilder(
    column: $table.haltFlagsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get noteEncrypted => $composableBuilder(
    column: $table.noteEncrypted,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CounterLapsesTableAnnotationComposer
    extends Composer<_$RecoveryDatabase, $CounterLapsesTable> {
  $$CounterLapsesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get counterId =>
      $composableBuilder(column: $table.counterId, builder: (column) => column);

  GeneratedColumn<String> get label =>
      $composableBuilder(column: $table.label, builder: (column) => column);

  GeneratedColumn<int> get priorStartMs => $composableBuilder(
    column: $table.priorStartMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lapseMs =>
      $composableBuilder(column: $table.lapseMs, builder: (column) => column);

  GeneratedColumn<int> get priorDays =>
      $composableBuilder(column: $table.priorDays, builder: (column) => column);

  GeneratedColumn<String> get haltFlagsJson => $composableBuilder(
    column: $table.haltFlagsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get noteEncrypted => $composableBuilder(
    column: $table.noteEncrypted,
    builder: (column) => column,
  );
}

class $$CounterLapsesTableTableManager
    extends
        RootTableManager<
          _$RecoveryDatabase,
          $CounterLapsesTable,
          CounterLapseRow,
          $$CounterLapsesTableFilterComposer,
          $$CounterLapsesTableOrderingComposer,
          $$CounterLapsesTableAnnotationComposer,
          $$CounterLapsesTableCreateCompanionBuilder,
          $$CounterLapsesTableUpdateCompanionBuilder,
          (
            CounterLapseRow,
            BaseReferences<
              _$RecoveryDatabase,
              $CounterLapsesTable,
              CounterLapseRow
            >,
          ),
          CounterLapseRow,
          PrefetchHooks Function()
        > {
  $$CounterLapsesTableTableManager(
    _$RecoveryDatabase db,
    $CounterLapsesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CounterLapsesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CounterLapsesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CounterLapsesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> counterId = const Value.absent(),
                Value<String> label = const Value.absent(),
                Value<int> priorStartMs = const Value.absent(),
                Value<int> lapseMs = const Value.absent(),
                Value<int> priorDays = const Value.absent(),
                Value<String> haltFlagsJson = const Value.absent(),
                Value<String> noteEncrypted = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CounterLapsesCompanion(
                id: id,
                counterId: counterId,
                label: label,
                priorStartMs: priorStartMs,
                lapseMs: lapseMs,
                priorDays: priorDays,
                haltFlagsJson: haltFlagsJson,
                noteEncrypted: noteEncrypted,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String counterId,
                required String label,
                required int priorStartMs,
                required int lapseMs,
                required int priorDays,
                Value<String> haltFlagsJson = const Value.absent(),
                Value<String> noteEncrypted = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CounterLapsesCompanion.insert(
                id: id,
                counterId: counterId,
                label: label,
                priorStartMs: priorStartMs,
                lapseMs: lapseMs,
                priorDays: priorDays,
                haltFlagsJson: haltFlagsJson,
                noteEncrypted: noteEncrypted,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CounterLapsesTableProcessedTableManager =
    ProcessedTableManager<
      _$RecoveryDatabase,
      $CounterLapsesTable,
      CounterLapseRow,
      $$CounterLapsesTableFilterComposer,
      $$CounterLapsesTableOrderingComposer,
      $$CounterLapsesTableAnnotationComposer,
      $$CounterLapsesTableCreateCompanionBuilder,
      $$CounterLapsesTableUpdateCompanionBuilder,
      (
        CounterLapseRow,
        BaseReferences<
          _$RecoveryDatabase,
          $CounterLapsesTable,
          CounterLapseRow
        >,
      ),
      CounterLapseRow,
      PrefetchHooks Function()
    >;
typedef $$EncryptedWorksheetsTableCreateCompanionBuilder =
    EncryptedWorksheetsCompanion Function({
      required String id,
      required String category,
      Value<bool> completed,
      required int updatedAtMs,
      Value<String> payloadEncrypted,
      Value<String?> signOffJson,
      Value<int> rowid,
    });
typedef $$EncryptedWorksheetsTableUpdateCompanionBuilder =
    EncryptedWorksheetsCompanion Function({
      Value<String> id,
      Value<String> category,
      Value<bool> completed,
      Value<int> updatedAtMs,
      Value<String> payloadEncrypted,
      Value<String?> signOffJson,
      Value<int> rowid,
    });

class $$EncryptedWorksheetsTableFilterComposer
    extends Composer<_$RecoveryDatabase, $EncryptedWorksheetsTable> {
  $$EncryptedWorksheetsTableFilterComposer({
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

  ColumnFilters<bool> get completed => $composableBuilder(
    column: $table.completed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadEncrypted => $composableBuilder(
    column: $table.payloadEncrypted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get signOffJson => $composableBuilder(
    column: $table.signOffJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$EncryptedWorksheetsTableOrderingComposer
    extends Composer<_$RecoveryDatabase, $EncryptedWorksheetsTable> {
  $$EncryptedWorksheetsTableOrderingComposer({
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

  ColumnOrderings<bool> get completed => $composableBuilder(
    column: $table.completed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadEncrypted => $composableBuilder(
    column: $table.payloadEncrypted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get signOffJson => $composableBuilder(
    column: $table.signOffJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$EncryptedWorksheetsTableAnnotationComposer
    extends Composer<_$RecoveryDatabase, $EncryptedWorksheetsTable> {
  $$EncryptedWorksheetsTableAnnotationComposer({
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

  GeneratedColumn<bool> get completed =>
      $composableBuilder(column: $table.completed, builder: (column) => column);

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payloadEncrypted => $composableBuilder(
    column: $table.payloadEncrypted,
    builder: (column) => column,
  );

  GeneratedColumn<String> get signOffJson => $composableBuilder(
    column: $table.signOffJson,
    builder: (column) => column,
  );
}

class $$EncryptedWorksheetsTableTableManager
    extends
        RootTableManager<
          _$RecoveryDatabase,
          $EncryptedWorksheetsTable,
          EncryptedWorksheetRow,
          $$EncryptedWorksheetsTableFilterComposer,
          $$EncryptedWorksheetsTableOrderingComposer,
          $$EncryptedWorksheetsTableAnnotationComposer,
          $$EncryptedWorksheetsTableCreateCompanionBuilder,
          $$EncryptedWorksheetsTableUpdateCompanionBuilder,
          (
            EncryptedWorksheetRow,
            BaseReferences<
              _$RecoveryDatabase,
              $EncryptedWorksheetsTable,
              EncryptedWorksheetRow
            >,
          ),
          EncryptedWorksheetRow,
          PrefetchHooks Function()
        > {
  $$EncryptedWorksheetsTableTableManager(
    _$RecoveryDatabase db,
    $EncryptedWorksheetsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$EncryptedWorksheetsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$EncryptedWorksheetsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$EncryptedWorksheetsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<bool> completed = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<String> payloadEncrypted = const Value.absent(),
                Value<String?> signOffJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EncryptedWorksheetsCompanion(
                id: id,
                category: category,
                completed: completed,
                updatedAtMs: updatedAtMs,
                payloadEncrypted: payloadEncrypted,
                signOffJson: signOffJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String category,
                Value<bool> completed = const Value.absent(),
                required int updatedAtMs,
                Value<String> payloadEncrypted = const Value.absent(),
                Value<String?> signOffJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EncryptedWorksheetsCompanion.insert(
                id: id,
                category: category,
                completed: completed,
                updatedAtMs: updatedAtMs,
                payloadEncrypted: payloadEncrypted,
                signOffJson: signOffJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$EncryptedWorksheetsTableProcessedTableManager =
    ProcessedTableManager<
      _$RecoveryDatabase,
      $EncryptedWorksheetsTable,
      EncryptedWorksheetRow,
      $$EncryptedWorksheetsTableFilterComposer,
      $$EncryptedWorksheetsTableOrderingComposer,
      $$EncryptedWorksheetsTableAnnotationComposer,
      $$EncryptedWorksheetsTableCreateCompanionBuilder,
      $$EncryptedWorksheetsTableUpdateCompanionBuilder,
      (
        EncryptedWorksheetRow,
        BaseReferences<
          _$RecoveryDatabase,
          $EncryptedWorksheetsTable,
          EncryptedWorksheetRow
        >,
      ),
      EncryptedWorksheetRow,
      PrefetchHooks Function()
    >;
typedef $$MetaprogressionStatesTableCreateCompanionBuilder =
    MetaprogressionStatesCompanion Function({
      required String id,
      Value<String> unlockedRelicsJson,
      Value<String> activeLoadoutJson,
      Value<String> questStatesJson,
      Value<String> weeklyArcJson,
      Value<String> statsJson,
      required int updatedAtMs,
      Value<int> rowid,
    });
typedef $$MetaprogressionStatesTableUpdateCompanionBuilder =
    MetaprogressionStatesCompanion Function({
      Value<String> id,
      Value<String> unlockedRelicsJson,
      Value<String> activeLoadoutJson,
      Value<String> questStatesJson,
      Value<String> weeklyArcJson,
      Value<String> statsJson,
      Value<int> updatedAtMs,
      Value<int> rowid,
    });

class $$MetaprogressionStatesTableFilterComposer
    extends Composer<_$RecoveryDatabase, $MetaprogressionStatesTable> {
  $$MetaprogressionStatesTableFilterComposer({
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

  ColumnFilters<String> get unlockedRelicsJson => $composableBuilder(
    column: $table.unlockedRelicsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get activeLoadoutJson => $composableBuilder(
    column: $table.activeLoadoutJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get questStatesJson => $composableBuilder(
    column: $table.questStatesJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get weeklyArcJson => $composableBuilder(
    column: $table.weeklyArcJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get statsJson => $composableBuilder(
    column: $table.statsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MetaprogressionStatesTableOrderingComposer
    extends Composer<_$RecoveryDatabase, $MetaprogressionStatesTable> {
  $$MetaprogressionStatesTableOrderingComposer({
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

  ColumnOrderings<String> get unlockedRelicsJson => $composableBuilder(
    column: $table.unlockedRelicsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get activeLoadoutJson => $composableBuilder(
    column: $table.activeLoadoutJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get questStatesJson => $composableBuilder(
    column: $table.questStatesJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get weeklyArcJson => $composableBuilder(
    column: $table.weeklyArcJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get statsJson => $composableBuilder(
    column: $table.statsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MetaprogressionStatesTableAnnotationComposer
    extends Composer<_$RecoveryDatabase, $MetaprogressionStatesTable> {
  $$MetaprogressionStatesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get unlockedRelicsJson => $composableBuilder(
    column: $table.unlockedRelicsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get activeLoadoutJson => $composableBuilder(
    column: $table.activeLoadoutJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get questStatesJson => $composableBuilder(
    column: $table.questStatesJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get weeklyArcJson => $composableBuilder(
    column: $table.weeklyArcJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get statsJson =>
      $composableBuilder(column: $table.statsJson, builder: (column) => column);

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );
}

class $$MetaprogressionStatesTableTableManager
    extends
        RootTableManager<
          _$RecoveryDatabase,
          $MetaprogressionStatesTable,
          MetaprogressionStateRow,
          $$MetaprogressionStatesTableFilterComposer,
          $$MetaprogressionStatesTableOrderingComposer,
          $$MetaprogressionStatesTableAnnotationComposer,
          $$MetaprogressionStatesTableCreateCompanionBuilder,
          $$MetaprogressionStatesTableUpdateCompanionBuilder,
          (
            MetaprogressionStateRow,
            BaseReferences<
              _$RecoveryDatabase,
              $MetaprogressionStatesTable,
              MetaprogressionStateRow
            >,
          ),
          MetaprogressionStateRow,
          PrefetchHooks Function()
        > {
  $$MetaprogressionStatesTableTableManager(
    _$RecoveryDatabase db,
    $MetaprogressionStatesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MetaprogressionStatesTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$MetaprogressionStatesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$MetaprogressionStatesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> unlockedRelicsJson = const Value.absent(),
                Value<String> activeLoadoutJson = const Value.absent(),
                Value<String> questStatesJson = const Value.absent(),
                Value<String> weeklyArcJson = const Value.absent(),
                Value<String> statsJson = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MetaprogressionStatesCompanion(
                id: id,
                unlockedRelicsJson: unlockedRelicsJson,
                activeLoadoutJson: activeLoadoutJson,
                questStatesJson: questStatesJson,
                weeklyArcJson: weeklyArcJson,
                statsJson: statsJson,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String> unlockedRelicsJson = const Value.absent(),
                Value<String> activeLoadoutJson = const Value.absent(),
                Value<String> questStatesJson = const Value.absent(),
                Value<String> weeklyArcJson = const Value.absent(),
                Value<String> statsJson = const Value.absent(),
                required int updatedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => MetaprogressionStatesCompanion.insert(
                id: id,
                unlockedRelicsJson: unlockedRelicsJson,
                activeLoadoutJson: activeLoadoutJson,
                questStatesJson: questStatesJson,
                weeklyArcJson: weeklyArcJson,
                statsJson: statsJson,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MetaprogressionStatesTableProcessedTableManager =
    ProcessedTableManager<
      _$RecoveryDatabase,
      $MetaprogressionStatesTable,
      MetaprogressionStateRow,
      $$MetaprogressionStatesTableFilterComposer,
      $$MetaprogressionStatesTableOrderingComposer,
      $$MetaprogressionStatesTableAnnotationComposer,
      $$MetaprogressionStatesTableCreateCompanionBuilder,
      $$MetaprogressionStatesTableUpdateCompanionBuilder,
      (
        MetaprogressionStateRow,
        BaseReferences<
          _$RecoveryDatabase,
          $MetaprogressionStatesTable,
          MetaprogressionStateRow
        >,
      ),
      MetaprogressionStateRow,
      PrefetchHooks Function()
    >;
typedef $$SyncOutboxEntriesTableCreateCompanionBuilder =
    SyncOutboxEntriesCompanion Function({
      required String id,
      required String ownerKeyHash,
      required String entityType,
      required String entityId,
      required String deltaEncrypted,
      required int sequence,
      required int createdAtMs,
      Value<bool> synced,
      Value<int> rowid,
    });
typedef $$SyncOutboxEntriesTableUpdateCompanionBuilder =
    SyncOutboxEntriesCompanion Function({
      Value<String> id,
      Value<String> ownerKeyHash,
      Value<String> entityType,
      Value<String> entityId,
      Value<String> deltaEncrypted,
      Value<int> sequence,
      Value<int> createdAtMs,
      Value<bool> synced,
      Value<int> rowid,
    });

class $$SyncOutboxEntriesTableFilterComposer
    extends Composer<_$RecoveryDatabase, $SyncOutboxEntriesTable> {
  $$SyncOutboxEntriesTableFilterComposer({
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

  ColumnFilters<String> get ownerKeyHash => $composableBuilder(
    column: $table.ownerKeyHash,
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

  ColumnFilters<String> get deltaEncrypted => $composableBuilder(
    column: $table.deltaEncrypted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sequence => $composableBuilder(
    column: $table.sequence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get synced => $composableBuilder(
    column: $table.synced,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncOutboxEntriesTableOrderingComposer
    extends Composer<_$RecoveryDatabase, $SyncOutboxEntriesTable> {
  $$SyncOutboxEntriesTableOrderingComposer({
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

  ColumnOrderings<String> get ownerKeyHash => $composableBuilder(
    column: $table.ownerKeyHash,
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

  ColumnOrderings<String> get deltaEncrypted => $composableBuilder(
    column: $table.deltaEncrypted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sequence => $composableBuilder(
    column: $table.sequence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get synced => $composableBuilder(
    column: $table.synced,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncOutboxEntriesTableAnnotationComposer
    extends Composer<_$RecoveryDatabase, $SyncOutboxEntriesTable> {
  $$SyncOutboxEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get ownerKeyHash => $composableBuilder(
    column: $table.ownerKeyHash,
    builder: (column) => column,
  );

  GeneratedColumn<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get entityId =>
      $composableBuilder(column: $table.entityId, builder: (column) => column);

  GeneratedColumn<String> get deltaEncrypted => $composableBuilder(
    column: $table.deltaEncrypted,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sequence =>
      $composableBuilder(column: $table.sequence, builder: (column) => column);

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get synced =>
      $composableBuilder(column: $table.synced, builder: (column) => column);
}

class $$SyncOutboxEntriesTableTableManager
    extends
        RootTableManager<
          _$RecoveryDatabase,
          $SyncOutboxEntriesTable,
          SyncOutboxEntry,
          $$SyncOutboxEntriesTableFilterComposer,
          $$SyncOutboxEntriesTableOrderingComposer,
          $$SyncOutboxEntriesTableAnnotationComposer,
          $$SyncOutboxEntriesTableCreateCompanionBuilder,
          $$SyncOutboxEntriesTableUpdateCompanionBuilder,
          (
            SyncOutboxEntry,
            BaseReferences<
              _$RecoveryDatabase,
              $SyncOutboxEntriesTable,
              SyncOutboxEntry
            >,
          ),
          SyncOutboxEntry,
          PrefetchHooks Function()
        > {
  $$SyncOutboxEntriesTableTableManager(
    _$RecoveryDatabase db,
    $SyncOutboxEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncOutboxEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncOutboxEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncOutboxEntriesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> ownerKeyHash = const Value.absent(),
                Value<String> entityType = const Value.absent(),
                Value<String> entityId = const Value.absent(),
                Value<String> deltaEncrypted = const Value.absent(),
                Value<int> sequence = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
                Value<bool> synced = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncOutboxEntriesCompanion(
                id: id,
                ownerKeyHash: ownerKeyHash,
                entityType: entityType,
                entityId: entityId,
                deltaEncrypted: deltaEncrypted,
                sequence: sequence,
                createdAtMs: createdAtMs,
                synced: synced,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String ownerKeyHash,
                required String entityType,
                required String entityId,
                required String deltaEncrypted,
                required int sequence,
                required int createdAtMs,
                Value<bool> synced = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncOutboxEntriesCompanion.insert(
                id: id,
                ownerKeyHash: ownerKeyHash,
                entityType: entityType,
                entityId: entityId,
                deltaEncrypted: deltaEncrypted,
                sequence: sequence,
                createdAtMs: createdAtMs,
                synced: synced,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncOutboxEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$RecoveryDatabase,
      $SyncOutboxEntriesTable,
      SyncOutboxEntry,
      $$SyncOutboxEntriesTableFilterComposer,
      $$SyncOutboxEntriesTableOrderingComposer,
      $$SyncOutboxEntriesTableAnnotationComposer,
      $$SyncOutboxEntriesTableCreateCompanionBuilder,
      $$SyncOutboxEntriesTableUpdateCompanionBuilder,
      (
        SyncOutboxEntry,
        BaseReferences<
          _$RecoveryDatabase,
          $SyncOutboxEntriesTable,
          SyncOutboxEntry
        >,
      ),
      SyncOutboxEntry,
      PrefetchHooks Function()
    >;
typedef $$SupportTicketsTableCreateCompanionBuilder =
    SupportTicketsCompanion Function({
      required String id,
      required String category,
      required String status,
      Value<String> noteEncrypted,
      required int createdAtMs,
      required int updatedAtMs,
      Value<int> reopenCount,
      Value<int> rowid,
    });
typedef $$SupportTicketsTableUpdateCompanionBuilder =
    SupportTicketsCompanion Function({
      Value<String> id,
      Value<String> category,
      Value<String> status,
      Value<String> noteEncrypted,
      Value<int> createdAtMs,
      Value<int> updatedAtMs,
      Value<int> reopenCount,
      Value<int> rowid,
    });

class $$SupportTicketsTableFilterComposer
    extends Composer<_$RecoveryDatabase, $SupportTicketsTable> {
  $$SupportTicketsTableFilterComposer({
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

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get noteEncrypted => $composableBuilder(
    column: $table.noteEncrypted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get reopenCount => $composableBuilder(
    column: $table.reopenCount,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SupportTicketsTableOrderingComposer
    extends Composer<_$RecoveryDatabase, $SupportTicketsTable> {
  $$SupportTicketsTableOrderingComposer({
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

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get noteEncrypted => $composableBuilder(
    column: $table.noteEncrypted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get reopenCount => $composableBuilder(
    column: $table.reopenCount,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SupportTicketsTableAnnotationComposer
    extends Composer<_$RecoveryDatabase, $SupportTicketsTable> {
  $$SupportTicketsTableAnnotationComposer({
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

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get noteEncrypted => $composableBuilder(
    column: $table.noteEncrypted,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get reopenCount => $composableBuilder(
    column: $table.reopenCount,
    builder: (column) => column,
  );
}

class $$SupportTicketsTableTableManager
    extends
        RootTableManager<
          _$RecoveryDatabase,
          $SupportTicketsTable,
          SupportTicket,
          $$SupportTicketsTableFilterComposer,
          $$SupportTicketsTableOrderingComposer,
          $$SupportTicketsTableAnnotationComposer,
          $$SupportTicketsTableCreateCompanionBuilder,
          $$SupportTicketsTableUpdateCompanionBuilder,
          (
            SupportTicket,
            BaseReferences<
              _$RecoveryDatabase,
              $SupportTicketsTable,
              SupportTicket
            >,
          ),
          SupportTicket,
          PrefetchHooks Function()
        > {
  $$SupportTicketsTableTableManager(
    _$RecoveryDatabase db,
    $SupportTicketsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SupportTicketsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SupportTicketsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SupportTicketsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> noteEncrypted = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> reopenCount = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SupportTicketsCompanion(
                id: id,
                category: category,
                status: status,
                noteEncrypted: noteEncrypted,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                reopenCount: reopenCount,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String category,
                required String status,
                Value<String> noteEncrypted = const Value.absent(),
                required int createdAtMs,
                required int updatedAtMs,
                Value<int> reopenCount = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SupportTicketsCompanion.insert(
                id: id,
                category: category,
                status: status,
                noteEncrypted: noteEncrypted,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                reopenCount: reopenCount,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SupportTicketsTableProcessedTableManager =
    ProcessedTableManager<
      _$RecoveryDatabase,
      $SupportTicketsTable,
      SupportTicket,
      $$SupportTicketsTableFilterComposer,
      $$SupportTicketsTableOrderingComposer,
      $$SupportTicketsTableAnnotationComposer,
      $$SupportTicketsTableCreateCompanionBuilder,
      $$SupportTicketsTableUpdateCompanionBuilder,
      (
        SupportTicket,
        BaseReferences<_$RecoveryDatabase, $SupportTicketsTable, SupportTicket>,
      ),
      SupportTicket,
      PrefetchHooks Function()
    >;

class $RecoveryDatabaseManager {
  final _$RecoveryDatabase _db;
  $RecoveryDatabaseManager(this._db);
  $$ProfilesTableTableManager get profiles =>
      $$ProfilesTableTableManager(_db, _db.profiles);
  $$CountersTableTableManager get counters =>
      $$CountersTableTableManager(_db, _db.counters);
  $$JournalEntriesTableTableManager get journalEntries =>
      $$JournalEntriesTableTableManager(_db, _db.journalEntries);
  $$ConstellationPointsTableTableManager get constellationPoints =>
      $$ConstellationPointsTableTableManager(_db, _db.constellationPoints);
  $$WeeklyGoalsTableTableManager get weeklyGoals =>
      $$WeeklyGoalsTableTableManager(_db, _db.weeklyGoals);
  $$WellnessCheckInsTableTableManager get wellnessCheckIns =>
      $$WellnessCheckInsTableTableManager(_db, _db.wellnessCheckIns);
  $$RecoveryPetsTableTableManager get recoveryPets =>
      $$RecoveryPetsTableTableManager(_db, _db.recoveryPets);
  $$PetEventsTableTableManager get petEvents =>
      $$PetEventsTableTableManager(_db, _db.petEvents);
  $$FeedPostsTableTableManager get feedPosts =>
      $$FeedPostsTableTableManager(_db, _db.feedPosts);
  $$FellowshipSyncsTableTableManager get fellowshipSyncs =>
      $$FellowshipSyncsTableTableManager(_db, _db.fellowshipSyncs);
  $$ActiveRaidsTableTableManager get activeRaids =>
      $$ActiveRaidsTableTableManager(_db, _db.activeRaids);
  $$RecoveryActionsTableTableManager get recoveryActions =>
      $$RecoveryActionsTableTableManager(_db, _db.recoveryActions);
  $$RewardReceiptsTableTableManager get rewardReceipts =>
      $$RewardReceiptsTableTableManager(_db, _db.rewardReceipts);
  $$RaidDamageReceiptsTableTableManager get raidDamageReceipts =>
      $$RaidDamageReceiptsTableTableManager(_db, _db.raidDamageReceipts);
  $$RaidVictoryReceiptsTableTableManager get raidVictoryReceipts =>
      $$RaidVictoryReceiptsTableTableManager(_db, _db.raidVictoryReceipts);
  $$CircleOutboxEntriesTableTableManager get circleOutboxEntries =>
      $$CircleOutboxEntriesTableTableManager(_db, _db.circleOutboxEntries);
  $$CravingLogsTableTableManager get cravingLogs =>
      $$CravingLogsTableTableManager(_db, _db.cravingLogs);
  $$CounterLapsesTableTableManager get counterLapses =>
      $$CounterLapsesTableTableManager(_db, _db.counterLapses);
  $$EncryptedWorksheetsTableTableManager get encryptedWorksheets =>
      $$EncryptedWorksheetsTableTableManager(_db, _db.encryptedWorksheets);
  $$MetaprogressionStatesTableTableManager get metaprogressionStates =>
      $$MetaprogressionStatesTableTableManager(_db, _db.metaprogressionStates);
  $$SyncOutboxEntriesTableTableManager get syncOutboxEntries =>
      $$SyncOutboxEntriesTableTableManager(_db, _db.syncOutboxEntries);
  $$SupportTicketsTableTableManager get supportTickets =>
      $$SupportTicketsTableTableManager(_db, _db.supportTickets);
}
