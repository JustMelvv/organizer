// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $AreasTable extends Areas with TableInfo<$AreasTable, Area> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AreasTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _iconMeta = const VerificationMeta('icon');
  @override
  late final GeneratedColumn<String> icon = GeneratedColumn<String>(
    'icon',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('folder'),
  );
  static const VerificationMeta _colorTokenMeta = const VerificationMeta(
    'colorToken',
  );
  @override
  late final GeneratedColumn<String> colorToken = GeneratedColumn<String>(
    'color_token',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('slate'),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<String> sortOrder = GeneratedColumn<String>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isArchivedMeta = const VerificationMeta(
    'isArchived',
  );
  @override
  late final GeneratedColumn<bool> isArchived = GeneratedColumn<bool>(
    'is_archived',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_archived" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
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
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    icon,
    colorToken,
    sortOrder,
    isArchived,
    createdAt,
    updatedAt,
    deletedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'areas';
  @override
  VerificationContext validateIntegrity(
    Insertable<Area> instance, {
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
    if (data.containsKey('icon')) {
      context.handle(
        _iconMeta,
        icon.isAcceptableOrUnknown(data['icon']!, _iconMeta),
      );
    }
    if (data.containsKey('color_token')) {
      context.handle(
        _colorTokenMeta,
        colorToken.isAcceptableOrUnknown(data['color_token']!, _colorTokenMeta),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    } else if (isInserting) {
      context.missing(_sortOrderMeta);
    }
    if (data.containsKey('is_archived')) {
      context.handle(
        _isArchivedMeta,
        isArchived.isAcceptableOrUnknown(data['is_archived']!, _isArchivedMeta),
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
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Area map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Area(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      icon: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon'],
      )!,
      colorToken: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}color_token'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sort_order'],
      )!,
      isArchived: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_archived'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
    );
  }

  @override
  $AreasTable createAlias(String alias) {
    return $AreasTable(attachedDatabase, alias);
  }
}

class Area extends DataClass implements Insertable<Area> {
  final String id;
  final String name;
  final String icon;
  final String colorToken;
  final String sortOrder;
  final bool isArchived;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;
  const Area({
    required this.id,
    required this.name,
    required this.icon,
    required this.colorToken,
    required this.sortOrder,
    required this.isArchived,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['icon'] = Variable<String>(icon);
    map['color_token'] = Variable<String>(colorToken);
    map['sort_order'] = Variable<String>(sortOrder);
    map['is_archived'] = Variable<bool>(isArchived);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    return map;
  }

  AreasCompanion toCompanion(bool nullToAbsent) {
    return AreasCompanion(
      id: Value(id),
      name: Value(name),
      icon: Value(icon),
      colorToken: Value(colorToken),
      sortOrder: Value(sortOrder),
      isArchived: Value(isArchived),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory Area.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Area(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      icon: serializer.fromJson<String>(json['icon']),
      colorToken: serializer.fromJson<String>(json['colorToken']),
      sortOrder: serializer.fromJson<String>(json['sortOrder']),
      isArchived: serializer.fromJson<bool>(json['isArchived']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'icon': serializer.toJson<String>(icon),
      'colorToken': serializer.toJson<String>(colorToken),
      'sortOrder': serializer.toJson<String>(sortOrder),
      'isArchived': serializer.toJson<bool>(isArchived),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
      'deletedAt': serializer.toJson<int?>(deletedAt),
    };
  }

  Area copyWith({
    String? id,
    String? name,
    String? icon,
    String? colorToken,
    String? sortOrder,
    bool? isArchived,
    int? createdAt,
    int? updatedAt,
    Value<int?> deletedAt = const Value.absent(),
  }) => Area(
    id: id ?? this.id,
    name: name ?? this.name,
    icon: icon ?? this.icon,
    colorToken: colorToken ?? this.colorToken,
    sortOrder: sortOrder ?? this.sortOrder,
    isArchived: isArchived ?? this.isArchived,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  Area copyWithCompanion(AreasCompanion data) {
    return Area(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      icon: data.icon.present ? data.icon.value : this.icon,
      colorToken: data.colorToken.present
          ? data.colorToken.value
          : this.colorToken,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      isArchived: data.isArchived.present
          ? data.isArchived.value
          : this.isArchived,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Area(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('icon: $icon, ')
          ..write('colorToken: $colorToken, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('isArchived: $isArchived, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    icon,
    colorToken,
    sortOrder,
    isArchived,
    createdAt,
    updatedAt,
    deletedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Area &&
          other.id == this.id &&
          other.name == this.name &&
          other.icon == this.icon &&
          other.colorToken == this.colorToken &&
          other.sortOrder == this.sortOrder &&
          other.isArchived == this.isArchived &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt);
}

class AreasCompanion extends UpdateCompanion<Area> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> icon;
  final Value<String> colorToken;
  final Value<String> sortOrder;
  final Value<bool> isArchived;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int?> deletedAt;
  final Value<int> rowid;
  const AreasCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.icon = const Value.absent(),
    this.colorToken = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.isArchived = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AreasCompanion.insert({
    required String id,
    required String name,
    this.icon = const Value.absent(),
    this.colorToken = const Value.absent(),
    required String sortOrder,
    this.isArchived = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       sortOrder = Value(sortOrder),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<Area> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? icon,
    Expression<String>? colorToken,
    Expression<String>? sortOrder,
    Expression<bool>? isArchived,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (icon != null) 'icon': icon,
      if (colorToken != null) 'color_token': colorToken,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (isArchived != null) 'is_archived': isArchived,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AreasCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? icon,
    Value<String>? colorToken,
    Value<String>? sortOrder,
    Value<bool>? isArchived,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int?>? deletedAt,
    Value<int>? rowid,
  }) {
    return AreasCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      icon: icon ?? this.icon,
      colorToken: colorToken ?? this.colorToken,
      sortOrder: sortOrder ?? this.sortOrder,
      isArchived: isArchived ?? this.isArchived,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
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
    if (icon.present) {
      map['icon'] = Variable<String>(icon.value);
    }
    if (colorToken.present) {
      map['color_token'] = Variable<String>(colorToken.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<String>(sortOrder.value);
    }
    if (isArchived.present) {
      map['is_archived'] = Variable<bool>(isArchived.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AreasCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('icon: $icon, ')
          ..write('colorToken: $colorToken, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('isArchived: $isArchived, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TagsTable extends Tags with TableInfo<$TagsTable, Tag> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TagsTable(this.attachedDatabase, [this._alias]);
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
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _colorTokenMeta = const VerificationMeta(
    'colorToken',
  );
  @override
  late final GeneratedColumn<String> colorToken = GeneratedColumn<String>(
    'color_token',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('slate'),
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
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    colorToken,
    createdAt,
    deletedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'tags';
  @override
  VerificationContext validateIntegrity(
    Insertable<Tag> instance, {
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
    if (data.containsKey('color_token')) {
      context.handle(
        _colorTokenMeta,
        colorToken.isAcceptableOrUnknown(data['color_token']!, _colorTokenMeta),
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
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Tag map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Tag(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      colorToken: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}color_token'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
    );
  }

  @override
  $TagsTable createAlias(String alias) {
    return $TagsTable(attachedDatabase, alias);
  }
}

class Tag extends DataClass implements Insertable<Tag> {
  final String id;
  final String name;
  final String colorToken;
  final int createdAt;
  final int? deletedAt;
  const Tag({
    required this.id,
    required this.name,
    required this.colorToken,
    required this.createdAt,
    this.deletedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['color_token'] = Variable<String>(colorToken);
    map['created_at'] = Variable<int>(createdAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    return map;
  }

  TagsCompanion toCompanion(bool nullToAbsent) {
    return TagsCompanion(
      id: Value(id),
      name: Value(name),
      colorToken: Value(colorToken),
      createdAt: Value(createdAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory Tag.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Tag(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      colorToken: serializer.fromJson<String>(json['colorToken']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'colorToken': serializer.toJson<String>(colorToken),
      'createdAt': serializer.toJson<int>(createdAt),
      'deletedAt': serializer.toJson<int?>(deletedAt),
    };
  }

  Tag copyWith({
    String? id,
    String? name,
    String? colorToken,
    int? createdAt,
    Value<int?> deletedAt = const Value.absent(),
  }) => Tag(
    id: id ?? this.id,
    name: name ?? this.name,
    colorToken: colorToken ?? this.colorToken,
    createdAt: createdAt ?? this.createdAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  Tag copyWithCompanion(TagsCompanion data) {
    return Tag(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      colorToken: data.colorToken.present
          ? data.colorToken.value
          : this.colorToken,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Tag(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('colorToken: $colorToken, ')
          ..write('createdAt: $createdAt, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, colorToken, createdAt, deletedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Tag &&
          other.id == this.id &&
          other.name == this.name &&
          other.colorToken == this.colorToken &&
          other.createdAt == this.createdAt &&
          other.deletedAt == this.deletedAt);
}

class TagsCompanion extends UpdateCompanion<Tag> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> colorToken;
  final Value<int> createdAt;
  final Value<int?> deletedAt;
  final Value<int> rowid;
  const TagsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.colorToken = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TagsCompanion.insert({
    required String id,
    required String name,
    this.colorToken = const Value.absent(),
    required int createdAt,
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       createdAt = Value(createdAt);
  static Insertable<Tag> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? colorToken,
    Expression<int>? createdAt,
    Expression<int>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (colorToken != null) 'color_token': colorToken,
      if (createdAt != null) 'created_at': createdAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TagsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? colorToken,
    Value<int>? createdAt,
    Value<int?>? deletedAt,
    Value<int>? rowid,
  }) {
    return TagsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      colorToken: colorToken ?? this.colorToken,
      createdAt: createdAt ?? this.createdAt,
      deletedAt: deletedAt ?? this.deletedAt,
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
    if (colorToken.present) {
      map['color_token'] = Variable<String>(colorToken.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TagsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('colorToken: $colorToken, ')
          ..write('createdAt: $createdAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $EntityLinksTable extends EntityLinks
    with TableInfo<$EntityLinksTable, EntityLink> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EntityLinksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceTypeMeta = const VerificationMeta(
    'sourceType',
  );
  @override
  late final GeneratedColumn<String> sourceType = GeneratedColumn<String>(
    'source_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  @override
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _targetTypeMeta = const VerificationMeta(
    'targetType',
  );
  @override
  late final GeneratedColumn<String> targetType = GeneratedColumn<String>(
    'target_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _targetIdMeta = const VerificationMeta(
    'targetId',
  );
  @override
  late final GeneratedColumn<String> targetId = GeneratedColumn<String>(
    'target_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _relationMeta = const VerificationMeta(
    'relation',
  );
  @override
  late final GeneratedColumn<String> relation = GeneratedColumn<String>(
    'relation',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _weightMeta = const VerificationMeta('weight');
  @override
  late final GeneratedColumn<double> weight = GeneratedColumn<double>(
    'weight',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(1.0),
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
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    sourceType,
    sourceId,
    targetType,
    targetId,
    relation,
    weight,
    createdAt,
    deletedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'entity_links';
  @override
  VerificationContext validateIntegrity(
    Insertable<EntityLink> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('source_type')) {
      context.handle(
        _sourceTypeMeta,
        sourceType.isAcceptableOrUnknown(data['source_type']!, _sourceTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceTypeMeta);
    }
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('target_type')) {
      context.handle(
        _targetTypeMeta,
        targetType.isAcceptableOrUnknown(data['target_type']!, _targetTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_targetTypeMeta);
    }
    if (data.containsKey('target_id')) {
      context.handle(
        _targetIdMeta,
        targetId.isAcceptableOrUnknown(data['target_id']!, _targetIdMeta),
      );
    } else if (isInserting) {
      context.missing(_targetIdMeta);
    }
    if (data.containsKey('relation')) {
      context.handle(
        _relationMeta,
        relation.isAcceptableOrUnknown(data['relation']!, _relationMeta),
      );
    } else if (isInserting) {
      context.missing(_relationMeta);
    }
    if (data.containsKey('weight')) {
      context.handle(
        _weightMeta,
        weight.isAcceptableOrUnknown(data['weight']!, _weightMeta),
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
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  EntityLink map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return EntityLink(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      sourceType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_type'],
      )!,
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      targetType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}target_type'],
      )!,
      targetId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}target_id'],
      )!,
      relation: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}relation'],
      )!,
      weight: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}weight'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
    );
  }

  @override
  $EntityLinksTable createAlias(String alias) {
    return $EntityLinksTable(attachedDatabase, alias);
  }
}

class EntityLink extends DataClass implements Insertable<EntityLink> {
  final String id;
  final String sourceType;
  final String sourceId;
  final String targetType;
  final String targetId;
  final String relation;
  final double weight;
  final int createdAt;
  final int? deletedAt;
  const EntityLink({
    required this.id,
    required this.sourceType,
    required this.sourceId,
    required this.targetType,
    required this.targetId,
    required this.relation,
    required this.weight,
    required this.createdAt,
    this.deletedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['source_type'] = Variable<String>(sourceType);
    map['source_id'] = Variable<String>(sourceId);
    map['target_type'] = Variable<String>(targetType);
    map['target_id'] = Variable<String>(targetId);
    map['relation'] = Variable<String>(relation);
    map['weight'] = Variable<double>(weight);
    map['created_at'] = Variable<int>(createdAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    return map;
  }

  EntityLinksCompanion toCompanion(bool nullToAbsent) {
    return EntityLinksCompanion(
      id: Value(id),
      sourceType: Value(sourceType),
      sourceId: Value(sourceId),
      targetType: Value(targetType),
      targetId: Value(targetId),
      relation: Value(relation),
      weight: Value(weight),
      createdAt: Value(createdAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory EntityLink.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return EntityLink(
      id: serializer.fromJson<String>(json['id']),
      sourceType: serializer.fromJson<String>(json['sourceType']),
      sourceId: serializer.fromJson<String>(json['sourceId']),
      targetType: serializer.fromJson<String>(json['targetType']),
      targetId: serializer.fromJson<String>(json['targetId']),
      relation: serializer.fromJson<String>(json['relation']),
      weight: serializer.fromJson<double>(json['weight']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'sourceType': serializer.toJson<String>(sourceType),
      'sourceId': serializer.toJson<String>(sourceId),
      'targetType': serializer.toJson<String>(targetType),
      'targetId': serializer.toJson<String>(targetId),
      'relation': serializer.toJson<String>(relation),
      'weight': serializer.toJson<double>(weight),
      'createdAt': serializer.toJson<int>(createdAt),
      'deletedAt': serializer.toJson<int?>(deletedAt),
    };
  }

  EntityLink copyWith({
    String? id,
    String? sourceType,
    String? sourceId,
    String? targetType,
    String? targetId,
    String? relation,
    double? weight,
    int? createdAt,
    Value<int?> deletedAt = const Value.absent(),
  }) => EntityLink(
    id: id ?? this.id,
    sourceType: sourceType ?? this.sourceType,
    sourceId: sourceId ?? this.sourceId,
    targetType: targetType ?? this.targetType,
    targetId: targetId ?? this.targetId,
    relation: relation ?? this.relation,
    weight: weight ?? this.weight,
    createdAt: createdAt ?? this.createdAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  EntityLink copyWithCompanion(EntityLinksCompanion data) {
    return EntityLink(
      id: data.id.present ? data.id.value : this.id,
      sourceType: data.sourceType.present
          ? data.sourceType.value
          : this.sourceType,
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      targetType: data.targetType.present
          ? data.targetType.value
          : this.targetType,
      targetId: data.targetId.present ? data.targetId.value : this.targetId,
      relation: data.relation.present ? data.relation.value : this.relation,
      weight: data.weight.present ? data.weight.value : this.weight,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('EntityLink(')
          ..write('id: $id, ')
          ..write('sourceType: $sourceType, ')
          ..write('sourceId: $sourceId, ')
          ..write('targetType: $targetType, ')
          ..write('targetId: $targetId, ')
          ..write('relation: $relation, ')
          ..write('weight: $weight, ')
          ..write('createdAt: $createdAt, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    sourceType,
    sourceId,
    targetType,
    targetId,
    relation,
    weight,
    createdAt,
    deletedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is EntityLink &&
          other.id == this.id &&
          other.sourceType == this.sourceType &&
          other.sourceId == this.sourceId &&
          other.targetType == this.targetType &&
          other.targetId == this.targetId &&
          other.relation == this.relation &&
          other.weight == this.weight &&
          other.createdAt == this.createdAt &&
          other.deletedAt == this.deletedAt);
}

class EntityLinksCompanion extends UpdateCompanion<EntityLink> {
  final Value<String> id;
  final Value<String> sourceType;
  final Value<String> sourceId;
  final Value<String> targetType;
  final Value<String> targetId;
  final Value<String> relation;
  final Value<double> weight;
  final Value<int> createdAt;
  final Value<int?> deletedAt;
  final Value<int> rowid;
  const EntityLinksCompanion({
    this.id = const Value.absent(),
    this.sourceType = const Value.absent(),
    this.sourceId = const Value.absent(),
    this.targetType = const Value.absent(),
    this.targetId = const Value.absent(),
    this.relation = const Value.absent(),
    this.weight = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  EntityLinksCompanion.insert({
    required String id,
    required String sourceType,
    required String sourceId,
    required String targetType,
    required String targetId,
    required String relation,
    this.weight = const Value.absent(),
    required int createdAt,
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       sourceType = Value(sourceType),
       sourceId = Value(sourceId),
       targetType = Value(targetType),
       targetId = Value(targetId),
       relation = Value(relation),
       createdAt = Value(createdAt);
  static Insertable<EntityLink> custom({
    Expression<String>? id,
    Expression<String>? sourceType,
    Expression<String>? sourceId,
    Expression<String>? targetType,
    Expression<String>? targetId,
    Expression<String>? relation,
    Expression<double>? weight,
    Expression<int>? createdAt,
    Expression<int>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sourceType != null) 'source_type': sourceType,
      if (sourceId != null) 'source_id': sourceId,
      if (targetType != null) 'target_type': targetType,
      if (targetId != null) 'target_id': targetId,
      if (relation != null) 'relation': relation,
      if (weight != null) 'weight': weight,
      if (createdAt != null) 'created_at': createdAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  EntityLinksCompanion copyWith({
    Value<String>? id,
    Value<String>? sourceType,
    Value<String>? sourceId,
    Value<String>? targetType,
    Value<String>? targetId,
    Value<String>? relation,
    Value<double>? weight,
    Value<int>? createdAt,
    Value<int?>? deletedAt,
    Value<int>? rowid,
  }) {
    return EntityLinksCompanion(
      id: id ?? this.id,
      sourceType: sourceType ?? this.sourceType,
      sourceId: sourceId ?? this.sourceId,
      targetType: targetType ?? this.targetType,
      targetId: targetId ?? this.targetId,
      relation: relation ?? this.relation,
      weight: weight ?? this.weight,
      createdAt: createdAt ?? this.createdAt,
      deletedAt: deletedAt ?? this.deletedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (sourceType.present) {
      map['source_type'] = Variable<String>(sourceType.value);
    }
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (targetType.present) {
      map['target_type'] = Variable<String>(targetType.value);
    }
    if (targetId.present) {
      map['target_id'] = Variable<String>(targetId.value);
    }
    if (relation.present) {
      map['relation'] = Variable<String>(relation.value);
    }
    if (weight.present) {
      map['weight'] = Variable<double>(weight.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EntityLinksCompanion(')
          ..write('id: $id, ')
          ..write('sourceType: $sourceType, ')
          ..write('sourceId: $sourceId, ')
          ..write('targetType: $targetType, ')
          ..write('targetId: $targetId, ')
          ..write('relation: $relation, ')
          ..write('weight: $weight, ')
          ..write('createdAt: $createdAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AppSettingsTable extends AppSettings
    with TableInfo<$AppSettingsTable, AppSettingsRecord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppSettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('singleton'),
  );
  static const VerificationMeta _autoUrgentDaysMeta = const VerificationMeta(
    'autoUrgentDays',
  );
  @override
  late final GeneratedColumn<int> autoUrgentDays = GeneratedColumn<int>(
    'auto_urgent_days',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(2),
  );
  static const VerificationMeta _habitAtRiskHourMeta = const VerificationMeta(
    'habitAtRiskHour',
  );
  @override
  late final GeneratedColumn<int> habitAtRiskHour = GeneratedColumn<int>(
    'habit_at_risk_hour',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(19),
  );
  static const VerificationMeta _dailyHabitsReminderEnabledMeta =
      const VerificationMeta('dailyHabitsReminderEnabled');
  @override
  late final GeneratedColumn<bool> dailyHabitsReminderEnabled =
      GeneratedColumn<bool>(
        'daily_habits_reminder_enabled',
        aliasedName,
        false,
        type: DriftSqlType.bool,
        requiredDuringInsert: false,
        defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("daily_habits_reminder_enabled" IN (0, 1))',
        ),
        defaultValue: const Constant(false),
      );
  static const VerificationMeta _dailyHabitsReminderTimeMeta =
      const VerificationMeta('dailyHabitsReminderTime');
  @override
  late final GeneratedColumn<String> dailyHabitsReminderTime =
      GeneratedColumn<String>(
        'daily_habits_reminder_time',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('20:00'),
      );
  static const VerificationMeta _defaultTaskRemindersJsonMeta =
      const VerificationMeta('defaultTaskRemindersJson');
  @override
  late final GeneratedColumn<String> defaultTaskRemindersJson =
      GeneratedColumn<String>(
        'default_task_reminders_json',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('[0]'),
      );
  static const VerificationMeta _accentColorTokenMeta = const VerificationMeta(
    'accentColorToken',
  );
  @override
  late final GeneratedColumn<String> accentColorToken = GeneratedColumn<String>(
    'accent_color_token',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('monochrome'),
  );
  static const VerificationMeta _syncFolderPathMeta = const VerificationMeta(
    'syncFolderPath',
  );
  @override
  late final GeneratedColumn<String> syncFolderPath = GeneratedColumn<String>(
    'sync_folder_path',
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
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _globalHotkeyMeta = const VerificationMeta(
    'globalHotkey',
  );
  @override
  late final GeneratedColumn<String> globalHotkey = GeneratedColumn<String>(
    'global_hotkey',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('ctrl+alt+space'),
  );
  static const VerificationMeta _minimizeToTrayMeta = const VerificationMeta(
    'minimizeToTray',
  );
  @override
  late final GeneratedColumn<bool> minimizeToTray = GeneratedColumn<bool>(
    'minimize_to_tray',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("minimize_to_tray" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    autoUrgentDays,
    habitAtRiskHour,
    dailyHabitsReminderEnabled,
    dailyHabitsReminderTime,
    defaultTaskRemindersJson,
    accentColorToken,
    syncFolderPath,
    deviceId,
    globalHotkey,
    minimizeToTray,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'app_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<AppSettingsRecord> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('auto_urgent_days')) {
      context.handle(
        _autoUrgentDaysMeta,
        autoUrgentDays.isAcceptableOrUnknown(
          data['auto_urgent_days']!,
          _autoUrgentDaysMeta,
        ),
      );
    }
    if (data.containsKey('habit_at_risk_hour')) {
      context.handle(
        _habitAtRiskHourMeta,
        habitAtRiskHour.isAcceptableOrUnknown(
          data['habit_at_risk_hour']!,
          _habitAtRiskHourMeta,
        ),
      );
    }
    if (data.containsKey('daily_habits_reminder_enabled')) {
      context.handle(
        _dailyHabitsReminderEnabledMeta,
        dailyHabitsReminderEnabled.isAcceptableOrUnknown(
          data['daily_habits_reminder_enabled']!,
          _dailyHabitsReminderEnabledMeta,
        ),
      );
    }
    if (data.containsKey('daily_habits_reminder_time')) {
      context.handle(
        _dailyHabitsReminderTimeMeta,
        dailyHabitsReminderTime.isAcceptableOrUnknown(
          data['daily_habits_reminder_time']!,
          _dailyHabitsReminderTimeMeta,
        ),
      );
    }
    if (data.containsKey('default_task_reminders_json')) {
      context.handle(
        _defaultTaskRemindersJsonMeta,
        defaultTaskRemindersJson.isAcceptableOrUnknown(
          data['default_task_reminders_json']!,
          _defaultTaskRemindersJsonMeta,
        ),
      );
    }
    if (data.containsKey('accent_color_token')) {
      context.handle(
        _accentColorTokenMeta,
        accentColorToken.isAcceptableOrUnknown(
          data['accent_color_token']!,
          _accentColorTokenMeta,
        ),
      );
    }
    if (data.containsKey('sync_folder_path')) {
      context.handle(
        _syncFolderPathMeta,
        syncFolderPath.isAcceptableOrUnknown(
          data['sync_folder_path']!,
          _syncFolderPathMeta,
        ),
      );
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_deviceIdMeta);
    }
    if (data.containsKey('global_hotkey')) {
      context.handle(
        _globalHotkeyMeta,
        globalHotkey.isAcceptableOrUnknown(
          data['global_hotkey']!,
          _globalHotkeyMeta,
        ),
      );
    }
    if (data.containsKey('minimize_to_tray')) {
      context.handle(
        _minimizeToTrayMeta,
        minimizeToTray.isAcceptableOrUnknown(
          data['minimize_to_tray']!,
          _minimizeToTrayMeta,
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
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AppSettingsRecord map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AppSettingsRecord(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      autoUrgentDays: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}auto_urgent_days'],
      )!,
      habitAtRiskHour: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}habit_at_risk_hour'],
      )!,
      dailyHabitsReminderEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}daily_habits_reminder_enabled'],
      )!,
      dailyHabitsReminderTime: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}daily_habits_reminder_time'],
      )!,
      defaultTaskRemindersJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}default_task_reminders_json'],
      )!,
      accentColorToken: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}accent_color_token'],
      )!,
      syncFolderPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sync_folder_path'],
      ),
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      )!,
      globalHotkey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}global_hotkey'],
      )!,
      minimizeToTray: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}minimize_to_tray'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $AppSettingsTable createAlias(String alias) {
    return $AppSettingsTable(attachedDatabase, alias);
  }
}

class AppSettingsRecord extends DataClass
    implements Insertable<AppSettingsRecord> {
  final String id;
  final int autoUrgentDays;
  final int habitAtRiskHour;
  final bool dailyHabitsReminderEnabled;
  final String dailyHabitsReminderTime;
  final String defaultTaskRemindersJson;
  final String accentColorToken;
  final String? syncFolderPath;
  final String deviceId;
  final String globalHotkey;
  final bool minimizeToTray;
  final int updatedAt;
  const AppSettingsRecord({
    required this.id,
    required this.autoUrgentDays,
    required this.habitAtRiskHour,
    required this.dailyHabitsReminderEnabled,
    required this.dailyHabitsReminderTime,
    required this.defaultTaskRemindersJson,
    required this.accentColorToken,
    this.syncFolderPath,
    required this.deviceId,
    required this.globalHotkey,
    required this.minimizeToTray,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['auto_urgent_days'] = Variable<int>(autoUrgentDays);
    map['habit_at_risk_hour'] = Variable<int>(habitAtRiskHour);
    map['daily_habits_reminder_enabled'] = Variable<bool>(
      dailyHabitsReminderEnabled,
    );
    map['daily_habits_reminder_time'] = Variable<String>(
      dailyHabitsReminderTime,
    );
    map['default_task_reminders_json'] = Variable<String>(
      defaultTaskRemindersJson,
    );
    map['accent_color_token'] = Variable<String>(accentColorToken);
    if (!nullToAbsent || syncFolderPath != null) {
      map['sync_folder_path'] = Variable<String>(syncFolderPath);
    }
    map['device_id'] = Variable<String>(deviceId);
    map['global_hotkey'] = Variable<String>(globalHotkey);
    map['minimize_to_tray'] = Variable<bool>(minimizeToTray);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  AppSettingsCompanion toCompanion(bool nullToAbsent) {
    return AppSettingsCompanion(
      id: Value(id),
      autoUrgentDays: Value(autoUrgentDays),
      habitAtRiskHour: Value(habitAtRiskHour),
      dailyHabitsReminderEnabled: Value(dailyHabitsReminderEnabled),
      dailyHabitsReminderTime: Value(dailyHabitsReminderTime),
      defaultTaskRemindersJson: Value(defaultTaskRemindersJson),
      accentColorToken: Value(accentColorToken),
      syncFolderPath: syncFolderPath == null && nullToAbsent
          ? const Value.absent()
          : Value(syncFolderPath),
      deviceId: Value(deviceId),
      globalHotkey: Value(globalHotkey),
      minimizeToTray: Value(minimizeToTray),
      updatedAt: Value(updatedAt),
    );
  }

  factory AppSettingsRecord.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AppSettingsRecord(
      id: serializer.fromJson<String>(json['id']),
      autoUrgentDays: serializer.fromJson<int>(json['autoUrgentDays']),
      habitAtRiskHour: serializer.fromJson<int>(json['habitAtRiskHour']),
      dailyHabitsReminderEnabled: serializer.fromJson<bool>(
        json['dailyHabitsReminderEnabled'],
      ),
      dailyHabitsReminderTime: serializer.fromJson<String>(
        json['dailyHabitsReminderTime'],
      ),
      defaultTaskRemindersJson: serializer.fromJson<String>(
        json['defaultTaskRemindersJson'],
      ),
      accentColorToken: serializer.fromJson<String>(json['accentColorToken']),
      syncFolderPath: serializer.fromJson<String?>(json['syncFolderPath']),
      deviceId: serializer.fromJson<String>(json['deviceId']),
      globalHotkey: serializer.fromJson<String>(json['globalHotkey']),
      minimizeToTray: serializer.fromJson<bool>(json['minimizeToTray']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'autoUrgentDays': serializer.toJson<int>(autoUrgentDays),
      'habitAtRiskHour': serializer.toJson<int>(habitAtRiskHour),
      'dailyHabitsReminderEnabled': serializer.toJson<bool>(
        dailyHabitsReminderEnabled,
      ),
      'dailyHabitsReminderTime': serializer.toJson<String>(
        dailyHabitsReminderTime,
      ),
      'defaultTaskRemindersJson': serializer.toJson<String>(
        defaultTaskRemindersJson,
      ),
      'accentColorToken': serializer.toJson<String>(accentColorToken),
      'syncFolderPath': serializer.toJson<String?>(syncFolderPath),
      'deviceId': serializer.toJson<String>(deviceId),
      'globalHotkey': serializer.toJson<String>(globalHotkey),
      'minimizeToTray': serializer.toJson<bool>(minimizeToTray),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  AppSettingsRecord copyWith({
    String? id,
    int? autoUrgentDays,
    int? habitAtRiskHour,
    bool? dailyHabitsReminderEnabled,
    String? dailyHabitsReminderTime,
    String? defaultTaskRemindersJson,
    String? accentColorToken,
    Value<String?> syncFolderPath = const Value.absent(),
    String? deviceId,
    String? globalHotkey,
    bool? minimizeToTray,
    int? updatedAt,
  }) => AppSettingsRecord(
    id: id ?? this.id,
    autoUrgentDays: autoUrgentDays ?? this.autoUrgentDays,
    habitAtRiskHour: habitAtRiskHour ?? this.habitAtRiskHour,
    dailyHabitsReminderEnabled:
        dailyHabitsReminderEnabled ?? this.dailyHabitsReminderEnabled,
    dailyHabitsReminderTime:
        dailyHabitsReminderTime ?? this.dailyHabitsReminderTime,
    defaultTaskRemindersJson:
        defaultTaskRemindersJson ?? this.defaultTaskRemindersJson,
    accentColorToken: accentColorToken ?? this.accentColorToken,
    syncFolderPath: syncFolderPath.present
        ? syncFolderPath.value
        : this.syncFolderPath,
    deviceId: deviceId ?? this.deviceId,
    globalHotkey: globalHotkey ?? this.globalHotkey,
    minimizeToTray: minimizeToTray ?? this.minimizeToTray,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  AppSettingsRecord copyWithCompanion(AppSettingsCompanion data) {
    return AppSettingsRecord(
      id: data.id.present ? data.id.value : this.id,
      autoUrgentDays: data.autoUrgentDays.present
          ? data.autoUrgentDays.value
          : this.autoUrgentDays,
      habitAtRiskHour: data.habitAtRiskHour.present
          ? data.habitAtRiskHour.value
          : this.habitAtRiskHour,
      dailyHabitsReminderEnabled: data.dailyHabitsReminderEnabled.present
          ? data.dailyHabitsReminderEnabled.value
          : this.dailyHabitsReminderEnabled,
      dailyHabitsReminderTime: data.dailyHabitsReminderTime.present
          ? data.dailyHabitsReminderTime.value
          : this.dailyHabitsReminderTime,
      defaultTaskRemindersJson: data.defaultTaskRemindersJson.present
          ? data.defaultTaskRemindersJson.value
          : this.defaultTaskRemindersJson,
      accentColorToken: data.accentColorToken.present
          ? data.accentColorToken.value
          : this.accentColorToken,
      syncFolderPath: data.syncFolderPath.present
          ? data.syncFolderPath.value
          : this.syncFolderPath,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      globalHotkey: data.globalHotkey.present
          ? data.globalHotkey.value
          : this.globalHotkey,
      minimizeToTray: data.minimizeToTray.present
          ? data.minimizeToTray.value
          : this.minimizeToTray,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AppSettingsRecord(')
          ..write('id: $id, ')
          ..write('autoUrgentDays: $autoUrgentDays, ')
          ..write('habitAtRiskHour: $habitAtRiskHour, ')
          ..write('dailyHabitsReminderEnabled: $dailyHabitsReminderEnabled, ')
          ..write('dailyHabitsReminderTime: $dailyHabitsReminderTime, ')
          ..write('defaultTaskRemindersJson: $defaultTaskRemindersJson, ')
          ..write('accentColorToken: $accentColorToken, ')
          ..write('syncFolderPath: $syncFolderPath, ')
          ..write('deviceId: $deviceId, ')
          ..write('globalHotkey: $globalHotkey, ')
          ..write('minimizeToTray: $minimizeToTray, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    autoUrgentDays,
    habitAtRiskHour,
    dailyHabitsReminderEnabled,
    dailyHabitsReminderTime,
    defaultTaskRemindersJson,
    accentColorToken,
    syncFolderPath,
    deviceId,
    globalHotkey,
    minimizeToTray,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AppSettingsRecord &&
          other.id == this.id &&
          other.autoUrgentDays == this.autoUrgentDays &&
          other.habitAtRiskHour == this.habitAtRiskHour &&
          other.dailyHabitsReminderEnabled == this.dailyHabitsReminderEnabled &&
          other.dailyHabitsReminderTime == this.dailyHabitsReminderTime &&
          other.defaultTaskRemindersJson == this.defaultTaskRemindersJson &&
          other.accentColorToken == this.accentColorToken &&
          other.syncFolderPath == this.syncFolderPath &&
          other.deviceId == this.deviceId &&
          other.globalHotkey == this.globalHotkey &&
          other.minimizeToTray == this.minimizeToTray &&
          other.updatedAt == this.updatedAt);
}

class AppSettingsCompanion extends UpdateCompanion<AppSettingsRecord> {
  final Value<String> id;
  final Value<int> autoUrgentDays;
  final Value<int> habitAtRiskHour;
  final Value<bool> dailyHabitsReminderEnabled;
  final Value<String> dailyHabitsReminderTime;
  final Value<String> defaultTaskRemindersJson;
  final Value<String> accentColorToken;
  final Value<String?> syncFolderPath;
  final Value<String> deviceId;
  final Value<String> globalHotkey;
  final Value<bool> minimizeToTray;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const AppSettingsCompanion({
    this.id = const Value.absent(),
    this.autoUrgentDays = const Value.absent(),
    this.habitAtRiskHour = const Value.absent(),
    this.dailyHabitsReminderEnabled = const Value.absent(),
    this.dailyHabitsReminderTime = const Value.absent(),
    this.defaultTaskRemindersJson = const Value.absent(),
    this.accentColorToken = const Value.absent(),
    this.syncFolderPath = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.globalHotkey = const Value.absent(),
    this.minimizeToTray = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AppSettingsCompanion.insert({
    this.id = const Value.absent(),
    this.autoUrgentDays = const Value.absent(),
    this.habitAtRiskHour = const Value.absent(),
    this.dailyHabitsReminderEnabled = const Value.absent(),
    this.dailyHabitsReminderTime = const Value.absent(),
    this.defaultTaskRemindersJson = const Value.absent(),
    this.accentColorToken = const Value.absent(),
    this.syncFolderPath = const Value.absent(),
    required String deviceId,
    this.globalHotkey = const Value.absent(),
    this.minimizeToTray = const Value.absent(),
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : deviceId = Value(deviceId),
       updatedAt = Value(updatedAt);
  static Insertable<AppSettingsRecord> custom({
    Expression<String>? id,
    Expression<int>? autoUrgentDays,
    Expression<int>? habitAtRiskHour,
    Expression<bool>? dailyHabitsReminderEnabled,
    Expression<String>? dailyHabitsReminderTime,
    Expression<String>? defaultTaskRemindersJson,
    Expression<String>? accentColorToken,
    Expression<String>? syncFolderPath,
    Expression<String>? deviceId,
    Expression<String>? globalHotkey,
    Expression<bool>? minimizeToTray,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (autoUrgentDays != null) 'auto_urgent_days': autoUrgentDays,
      if (habitAtRiskHour != null) 'habit_at_risk_hour': habitAtRiskHour,
      if (dailyHabitsReminderEnabled != null)
        'daily_habits_reminder_enabled': dailyHabitsReminderEnabled,
      if (dailyHabitsReminderTime != null)
        'daily_habits_reminder_time': dailyHabitsReminderTime,
      if (defaultTaskRemindersJson != null)
        'default_task_reminders_json': defaultTaskRemindersJson,
      if (accentColorToken != null) 'accent_color_token': accentColorToken,
      if (syncFolderPath != null) 'sync_folder_path': syncFolderPath,
      if (deviceId != null) 'device_id': deviceId,
      if (globalHotkey != null) 'global_hotkey': globalHotkey,
      if (minimizeToTray != null) 'minimize_to_tray': minimizeToTray,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AppSettingsCompanion copyWith({
    Value<String>? id,
    Value<int>? autoUrgentDays,
    Value<int>? habitAtRiskHour,
    Value<bool>? dailyHabitsReminderEnabled,
    Value<String>? dailyHabitsReminderTime,
    Value<String>? defaultTaskRemindersJson,
    Value<String>? accentColorToken,
    Value<String?>? syncFolderPath,
    Value<String>? deviceId,
    Value<String>? globalHotkey,
    Value<bool>? minimizeToTray,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return AppSettingsCompanion(
      id: id ?? this.id,
      autoUrgentDays: autoUrgentDays ?? this.autoUrgentDays,
      habitAtRiskHour: habitAtRiskHour ?? this.habitAtRiskHour,
      dailyHabitsReminderEnabled:
          dailyHabitsReminderEnabled ?? this.dailyHabitsReminderEnabled,
      dailyHabitsReminderTime:
          dailyHabitsReminderTime ?? this.dailyHabitsReminderTime,
      defaultTaskRemindersJson:
          defaultTaskRemindersJson ?? this.defaultTaskRemindersJson,
      accentColorToken: accentColorToken ?? this.accentColorToken,
      syncFolderPath: syncFolderPath ?? this.syncFolderPath,
      deviceId: deviceId ?? this.deviceId,
      globalHotkey: globalHotkey ?? this.globalHotkey,
      minimizeToTray: minimizeToTray ?? this.minimizeToTray,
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
    if (autoUrgentDays.present) {
      map['auto_urgent_days'] = Variable<int>(autoUrgentDays.value);
    }
    if (habitAtRiskHour.present) {
      map['habit_at_risk_hour'] = Variable<int>(habitAtRiskHour.value);
    }
    if (dailyHabitsReminderEnabled.present) {
      map['daily_habits_reminder_enabled'] = Variable<bool>(
        dailyHabitsReminderEnabled.value,
      );
    }
    if (dailyHabitsReminderTime.present) {
      map['daily_habits_reminder_time'] = Variable<String>(
        dailyHabitsReminderTime.value,
      );
    }
    if (defaultTaskRemindersJson.present) {
      map['default_task_reminders_json'] = Variable<String>(
        defaultTaskRemindersJson.value,
      );
    }
    if (accentColorToken.present) {
      map['accent_color_token'] = Variable<String>(accentColorToken.value);
    }
    if (syncFolderPath.present) {
      map['sync_folder_path'] = Variable<String>(syncFolderPath.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (globalHotkey.present) {
      map['global_hotkey'] = Variable<String>(globalHotkey.value);
    }
    if (minimizeToTray.present) {
      map['minimize_to_tray'] = Variable<bool>(minimizeToTray.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AppSettingsCompanion(')
          ..write('id: $id, ')
          ..write('autoUrgentDays: $autoUrgentDays, ')
          ..write('habitAtRiskHour: $habitAtRiskHour, ')
          ..write('dailyHabitsReminderEnabled: $dailyHabitsReminderEnabled, ')
          ..write('dailyHabitsReminderTime: $dailyHabitsReminderTime, ')
          ..write('defaultTaskRemindersJson: $defaultTaskRemindersJson, ')
          ..write('accentColorToken: $accentColorToken, ')
          ..write('syncFolderPath: $syncFolderPath, ')
          ..write('deviceId: $deviceId, ')
          ..write('globalHotkey: $globalHotkey, ')
          ..write('minimizeToTray: $minimizeToTray, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ProjectsTable extends Projects with TableInfo<$ProjectsTable, Project> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ProjectsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _areaIdMeta = const VerificationMeta('areaId');
  @override
  late final GeneratedColumn<String> areaId = GeneratedColumn<String>(
    'area_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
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
  static const VerificationMeta _descriptionMdMeta = const VerificationMeta(
    'descriptionMd',
  );
  @override
  late final GeneratedColumn<String> descriptionMd = GeneratedColumn<String>(
    'description_md',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _iconMeta = const VerificationMeta('icon');
  @override
  late final GeneratedColumn<String> icon = GeneratedColumn<String>(
    'icon',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _colorTokenMeta = const VerificationMeta(
    'colorToken',
  );
  @override
  late final GeneratedColumn<String> colorToken = GeneratedColumn<String>(
    'color_token',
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
    requiredDuringInsert: false,
    defaultValue: const Constant('active'),
  );
  static const VerificationMeta _useStatusSectionsMeta = const VerificationMeta(
    'useStatusSections',
  );
  @override
  late final GeneratedColumn<bool> useStatusSections = GeneratedColumn<bool>(
    'use_status_sections',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("use_status_sections" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _visibleStatusesJsonMeta =
      const VerificationMeta('visibleStatusesJson');
  @override
  late final GeneratedColumn<String> visibleStatusesJson =
      GeneratedColumn<String>(
        'visible_statuses_json',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _filterJsonMeta = const VerificationMeta(
    'filterJson',
  );
  @override
  late final GeneratedColumn<String> filterJson = GeneratedColumn<String>(
    'filter_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isMultiworkMeta = const VerificationMeta(
    'isMultiwork',
  );
  @override
  late final GeneratedColumn<bool> isMultiwork = GeneratedColumn<bool>(
    'is_multiwork',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_multiwork" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _ownerMemberIdMeta = const VerificationMeta(
    'ownerMemberId',
  );
  @override
  late final GeneratedColumn<String> ownerMemberId = GeneratedColumn<String>(
    'owner_member_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _currentMemberIdMeta = const VerificationMeta(
    'currentMemberId',
  );
  @override
  late final GeneratedColumn<String> currentMemberId = GeneratedColumn<String>(
    'current_member_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _currentMemberNicknameMeta =
      const VerificationMeta('currentMemberNickname');
  @override
  late final GeneratedColumn<String> currentMemberNickname =
      GeneratedColumn<String>(
        'current_member_nickname',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<String> sortOrder = GeneratedColumn<String>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.string,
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
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    areaId,
    name,
    descriptionMd,
    icon,
    colorToken,
    status,
    useStatusSections,
    visibleStatusesJson,
    filterJson,
    isMultiwork,
    ownerMemberId,
    currentMemberId,
    currentMemberNickname,
    sortOrder,
    createdAt,
    updatedAt,
    deletedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'projects';
  @override
  VerificationContext validateIntegrity(
    Insertable<Project> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('area_id')) {
      context.handle(
        _areaIdMeta,
        areaId.isAcceptableOrUnknown(data['area_id']!, _areaIdMeta),
      );
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('description_md')) {
      context.handle(
        _descriptionMdMeta,
        descriptionMd.isAcceptableOrUnknown(
          data['description_md']!,
          _descriptionMdMeta,
        ),
      );
    }
    if (data.containsKey('icon')) {
      context.handle(
        _iconMeta,
        icon.isAcceptableOrUnknown(data['icon']!, _iconMeta),
      );
    }
    if (data.containsKey('color_token')) {
      context.handle(
        _colorTokenMeta,
        colorToken.isAcceptableOrUnknown(data['color_token']!, _colorTokenMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('use_status_sections')) {
      context.handle(
        _useStatusSectionsMeta,
        useStatusSections.isAcceptableOrUnknown(
          data['use_status_sections']!,
          _useStatusSectionsMeta,
        ),
      );
    }
    if (data.containsKey('visible_statuses_json')) {
      context.handle(
        _visibleStatusesJsonMeta,
        visibleStatusesJson.isAcceptableOrUnknown(
          data['visible_statuses_json']!,
          _visibleStatusesJsonMeta,
        ),
      );
    }
    if (data.containsKey('filter_json')) {
      context.handle(
        _filterJsonMeta,
        filterJson.isAcceptableOrUnknown(data['filter_json']!, _filterJsonMeta),
      );
    }
    if (data.containsKey('is_multiwork')) {
      context.handle(
        _isMultiworkMeta,
        isMultiwork.isAcceptableOrUnknown(
          data['is_multiwork']!,
          _isMultiworkMeta,
        ),
      );
    }
    if (data.containsKey('owner_member_id')) {
      context.handle(
        _ownerMemberIdMeta,
        ownerMemberId.isAcceptableOrUnknown(
          data['owner_member_id']!,
          _ownerMemberIdMeta,
        ),
      );
    }
    if (data.containsKey('current_member_id')) {
      context.handle(
        _currentMemberIdMeta,
        currentMemberId.isAcceptableOrUnknown(
          data['current_member_id']!,
          _currentMemberIdMeta,
        ),
      );
    }
    if (data.containsKey('current_member_nickname')) {
      context.handle(
        _currentMemberNicknameMeta,
        currentMemberNickname.isAcceptableOrUnknown(
          data['current_member_nickname']!,
          _currentMemberNicknameMeta,
        ),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    } else if (isInserting) {
      context.missing(_sortOrderMeta);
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
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Project map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Project(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      areaId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}area_id'],
      ),
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      descriptionMd: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description_md'],
      ),
      icon: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon'],
      ),
      colorToken: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}color_token'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      useStatusSections: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}use_status_sections'],
      )!,
      visibleStatusesJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}visible_statuses_json'],
      ),
      filterJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}filter_json'],
      ),
      isMultiwork: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_multiwork'],
      )!,
      ownerMemberId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_member_id'],
      ),
      currentMemberId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}current_member_id'],
      ),
      currentMemberNickname: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}current_member_nickname'],
      ),
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sort_order'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
    );
  }

  @override
  $ProjectsTable createAlias(String alias) {
    return $ProjectsTable(attachedDatabase, alias);
  }
}

class Project extends DataClass implements Insertable<Project> {
  final String id;
  final String? areaId;
  final String name;
  final String? descriptionMd;
  final String? icon;
  final String? colorToken;
  final String status;
  final bool useStatusSections;
  final String? visibleStatusesJson;
  final String? filterJson;
  final bool isMultiwork;
  final String? ownerMemberId;
  final String? currentMemberId;
  final String? currentMemberNickname;
  final String sortOrder;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;
  const Project({
    required this.id,
    this.areaId,
    required this.name,
    this.descriptionMd,
    this.icon,
    this.colorToken,
    required this.status,
    required this.useStatusSections,
    this.visibleStatusesJson,
    this.filterJson,
    required this.isMultiwork,
    this.ownerMemberId,
    this.currentMemberId,
    this.currentMemberNickname,
    required this.sortOrder,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || areaId != null) {
      map['area_id'] = Variable<String>(areaId);
    }
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || descriptionMd != null) {
      map['description_md'] = Variable<String>(descriptionMd);
    }
    if (!nullToAbsent || icon != null) {
      map['icon'] = Variable<String>(icon);
    }
    if (!nullToAbsent || colorToken != null) {
      map['color_token'] = Variable<String>(colorToken);
    }
    map['status'] = Variable<String>(status);
    map['use_status_sections'] = Variable<bool>(useStatusSections);
    if (!nullToAbsent || visibleStatusesJson != null) {
      map['visible_statuses_json'] = Variable<String>(visibleStatusesJson);
    }
    if (!nullToAbsent || filterJson != null) {
      map['filter_json'] = Variable<String>(filterJson);
    }
    map['is_multiwork'] = Variable<bool>(isMultiwork);
    if (!nullToAbsent || ownerMemberId != null) {
      map['owner_member_id'] = Variable<String>(ownerMemberId);
    }
    if (!nullToAbsent || currentMemberId != null) {
      map['current_member_id'] = Variable<String>(currentMemberId);
    }
    if (!nullToAbsent || currentMemberNickname != null) {
      map['current_member_nickname'] = Variable<String>(currentMemberNickname);
    }
    map['sort_order'] = Variable<String>(sortOrder);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    return map;
  }

  ProjectsCompanion toCompanion(bool nullToAbsent) {
    return ProjectsCompanion(
      id: Value(id),
      areaId: areaId == null && nullToAbsent
          ? const Value.absent()
          : Value(areaId),
      name: Value(name),
      descriptionMd: descriptionMd == null && nullToAbsent
          ? const Value.absent()
          : Value(descriptionMd),
      icon: icon == null && nullToAbsent ? const Value.absent() : Value(icon),
      colorToken: colorToken == null && nullToAbsent
          ? const Value.absent()
          : Value(colorToken),
      status: Value(status),
      useStatusSections: Value(useStatusSections),
      visibleStatusesJson: visibleStatusesJson == null && nullToAbsent
          ? const Value.absent()
          : Value(visibleStatusesJson),
      filterJson: filterJson == null && nullToAbsent
          ? const Value.absent()
          : Value(filterJson),
      isMultiwork: Value(isMultiwork),
      ownerMemberId: ownerMemberId == null && nullToAbsent
          ? const Value.absent()
          : Value(ownerMemberId),
      currentMemberId: currentMemberId == null && nullToAbsent
          ? const Value.absent()
          : Value(currentMemberId),
      currentMemberNickname: currentMemberNickname == null && nullToAbsent
          ? const Value.absent()
          : Value(currentMemberNickname),
      sortOrder: Value(sortOrder),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory Project.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Project(
      id: serializer.fromJson<String>(json['id']),
      areaId: serializer.fromJson<String?>(json['areaId']),
      name: serializer.fromJson<String>(json['name']),
      descriptionMd: serializer.fromJson<String?>(json['descriptionMd']),
      icon: serializer.fromJson<String?>(json['icon']),
      colorToken: serializer.fromJson<String?>(json['colorToken']),
      status: serializer.fromJson<String>(json['status']),
      useStatusSections: serializer.fromJson<bool>(json['useStatusSections']),
      visibleStatusesJson: serializer.fromJson<String?>(
        json['visibleStatusesJson'],
      ),
      filterJson: serializer.fromJson<String?>(json['filterJson']),
      isMultiwork: serializer.fromJson<bool>(json['isMultiwork']),
      ownerMemberId: serializer.fromJson<String?>(json['ownerMemberId']),
      currentMemberId: serializer.fromJson<String?>(json['currentMemberId']),
      currentMemberNickname: serializer.fromJson<String?>(
        json['currentMemberNickname'],
      ),
      sortOrder: serializer.fromJson<String>(json['sortOrder']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'areaId': serializer.toJson<String?>(areaId),
      'name': serializer.toJson<String>(name),
      'descriptionMd': serializer.toJson<String?>(descriptionMd),
      'icon': serializer.toJson<String?>(icon),
      'colorToken': serializer.toJson<String?>(colorToken),
      'status': serializer.toJson<String>(status),
      'useStatusSections': serializer.toJson<bool>(useStatusSections),
      'visibleStatusesJson': serializer.toJson<String?>(visibleStatusesJson),
      'filterJson': serializer.toJson<String?>(filterJson),
      'isMultiwork': serializer.toJson<bool>(isMultiwork),
      'ownerMemberId': serializer.toJson<String?>(ownerMemberId),
      'currentMemberId': serializer.toJson<String?>(currentMemberId),
      'currentMemberNickname': serializer.toJson<String?>(
        currentMemberNickname,
      ),
      'sortOrder': serializer.toJson<String>(sortOrder),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
      'deletedAt': serializer.toJson<int?>(deletedAt),
    };
  }

  Project copyWith({
    String? id,
    Value<String?> areaId = const Value.absent(),
    String? name,
    Value<String?> descriptionMd = const Value.absent(),
    Value<String?> icon = const Value.absent(),
    Value<String?> colorToken = const Value.absent(),
    String? status,
    bool? useStatusSections,
    Value<String?> visibleStatusesJson = const Value.absent(),
    Value<String?> filterJson = const Value.absent(),
    bool? isMultiwork,
    Value<String?> ownerMemberId = const Value.absent(),
    Value<String?> currentMemberId = const Value.absent(),
    Value<String?> currentMemberNickname = const Value.absent(),
    String? sortOrder,
    int? createdAt,
    int? updatedAt,
    Value<int?> deletedAt = const Value.absent(),
  }) => Project(
    id: id ?? this.id,
    areaId: areaId.present ? areaId.value : this.areaId,
    name: name ?? this.name,
    descriptionMd: descriptionMd.present
        ? descriptionMd.value
        : this.descriptionMd,
    icon: icon.present ? icon.value : this.icon,
    colorToken: colorToken.present ? colorToken.value : this.colorToken,
    status: status ?? this.status,
    useStatusSections: useStatusSections ?? this.useStatusSections,
    visibleStatusesJson: visibleStatusesJson.present
        ? visibleStatusesJson.value
        : this.visibleStatusesJson,
    filterJson: filterJson.present ? filterJson.value : this.filterJson,
    isMultiwork: isMultiwork ?? this.isMultiwork,
    ownerMemberId: ownerMemberId.present
        ? ownerMemberId.value
        : this.ownerMemberId,
    currentMemberId: currentMemberId.present
        ? currentMemberId.value
        : this.currentMemberId,
    currentMemberNickname: currentMemberNickname.present
        ? currentMemberNickname.value
        : this.currentMemberNickname,
    sortOrder: sortOrder ?? this.sortOrder,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  Project copyWithCompanion(ProjectsCompanion data) {
    return Project(
      id: data.id.present ? data.id.value : this.id,
      areaId: data.areaId.present ? data.areaId.value : this.areaId,
      name: data.name.present ? data.name.value : this.name,
      descriptionMd: data.descriptionMd.present
          ? data.descriptionMd.value
          : this.descriptionMd,
      icon: data.icon.present ? data.icon.value : this.icon,
      colorToken: data.colorToken.present
          ? data.colorToken.value
          : this.colorToken,
      status: data.status.present ? data.status.value : this.status,
      useStatusSections: data.useStatusSections.present
          ? data.useStatusSections.value
          : this.useStatusSections,
      visibleStatusesJson: data.visibleStatusesJson.present
          ? data.visibleStatusesJson.value
          : this.visibleStatusesJson,
      filterJson: data.filterJson.present
          ? data.filterJson.value
          : this.filterJson,
      isMultiwork: data.isMultiwork.present
          ? data.isMultiwork.value
          : this.isMultiwork,
      ownerMemberId: data.ownerMemberId.present
          ? data.ownerMemberId.value
          : this.ownerMemberId,
      currentMemberId: data.currentMemberId.present
          ? data.currentMemberId.value
          : this.currentMemberId,
      currentMemberNickname: data.currentMemberNickname.present
          ? data.currentMemberNickname.value
          : this.currentMemberNickname,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Project(')
          ..write('id: $id, ')
          ..write('areaId: $areaId, ')
          ..write('name: $name, ')
          ..write('descriptionMd: $descriptionMd, ')
          ..write('icon: $icon, ')
          ..write('colorToken: $colorToken, ')
          ..write('status: $status, ')
          ..write('useStatusSections: $useStatusSections, ')
          ..write('visibleStatusesJson: $visibleStatusesJson, ')
          ..write('filterJson: $filterJson, ')
          ..write('isMultiwork: $isMultiwork, ')
          ..write('ownerMemberId: $ownerMemberId, ')
          ..write('currentMemberId: $currentMemberId, ')
          ..write('currentMemberNickname: $currentMemberNickname, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    areaId,
    name,
    descriptionMd,
    icon,
    colorToken,
    status,
    useStatusSections,
    visibleStatusesJson,
    filterJson,
    isMultiwork,
    ownerMemberId,
    currentMemberId,
    currentMemberNickname,
    sortOrder,
    createdAt,
    updatedAt,
    deletedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Project &&
          other.id == this.id &&
          other.areaId == this.areaId &&
          other.name == this.name &&
          other.descriptionMd == this.descriptionMd &&
          other.icon == this.icon &&
          other.colorToken == this.colorToken &&
          other.status == this.status &&
          other.useStatusSections == this.useStatusSections &&
          other.visibleStatusesJson == this.visibleStatusesJson &&
          other.filterJson == this.filterJson &&
          other.isMultiwork == this.isMultiwork &&
          other.ownerMemberId == this.ownerMemberId &&
          other.currentMemberId == this.currentMemberId &&
          other.currentMemberNickname == this.currentMemberNickname &&
          other.sortOrder == this.sortOrder &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt);
}

class ProjectsCompanion extends UpdateCompanion<Project> {
  final Value<String> id;
  final Value<String?> areaId;
  final Value<String> name;
  final Value<String?> descriptionMd;
  final Value<String?> icon;
  final Value<String?> colorToken;
  final Value<String> status;
  final Value<bool> useStatusSections;
  final Value<String?> visibleStatusesJson;
  final Value<String?> filterJson;
  final Value<bool> isMultiwork;
  final Value<String?> ownerMemberId;
  final Value<String?> currentMemberId;
  final Value<String?> currentMemberNickname;
  final Value<String> sortOrder;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int?> deletedAt;
  final Value<int> rowid;
  const ProjectsCompanion({
    this.id = const Value.absent(),
    this.areaId = const Value.absent(),
    this.name = const Value.absent(),
    this.descriptionMd = const Value.absent(),
    this.icon = const Value.absent(),
    this.colorToken = const Value.absent(),
    this.status = const Value.absent(),
    this.useStatusSections = const Value.absent(),
    this.visibleStatusesJson = const Value.absent(),
    this.filterJson = const Value.absent(),
    this.isMultiwork = const Value.absent(),
    this.ownerMemberId = const Value.absent(),
    this.currentMemberId = const Value.absent(),
    this.currentMemberNickname = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ProjectsCompanion.insert({
    required String id,
    this.areaId = const Value.absent(),
    required String name,
    this.descriptionMd = const Value.absent(),
    this.icon = const Value.absent(),
    this.colorToken = const Value.absent(),
    this.status = const Value.absent(),
    this.useStatusSections = const Value.absent(),
    this.visibleStatusesJson = const Value.absent(),
    this.filterJson = const Value.absent(),
    this.isMultiwork = const Value.absent(),
    this.ownerMemberId = const Value.absent(),
    this.currentMemberId = const Value.absent(),
    this.currentMemberNickname = const Value.absent(),
    required String sortOrder,
    required int createdAt,
    required int updatedAt,
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       sortOrder = Value(sortOrder),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<Project> custom({
    Expression<String>? id,
    Expression<String>? areaId,
    Expression<String>? name,
    Expression<String>? descriptionMd,
    Expression<String>? icon,
    Expression<String>? colorToken,
    Expression<String>? status,
    Expression<bool>? useStatusSections,
    Expression<String>? visibleStatusesJson,
    Expression<String>? filterJson,
    Expression<bool>? isMultiwork,
    Expression<String>? ownerMemberId,
    Expression<String>? currentMemberId,
    Expression<String>? currentMemberNickname,
    Expression<String>? sortOrder,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (areaId != null) 'area_id': areaId,
      if (name != null) 'name': name,
      if (descriptionMd != null) 'description_md': descriptionMd,
      if (icon != null) 'icon': icon,
      if (colorToken != null) 'color_token': colorToken,
      if (status != null) 'status': status,
      if (useStatusSections != null) 'use_status_sections': useStatusSections,
      if (visibleStatusesJson != null)
        'visible_statuses_json': visibleStatusesJson,
      if (filterJson != null) 'filter_json': filterJson,
      if (isMultiwork != null) 'is_multiwork': isMultiwork,
      if (ownerMemberId != null) 'owner_member_id': ownerMemberId,
      if (currentMemberId != null) 'current_member_id': currentMemberId,
      if (currentMemberNickname != null)
        'current_member_nickname': currentMemberNickname,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ProjectsCompanion copyWith({
    Value<String>? id,
    Value<String?>? areaId,
    Value<String>? name,
    Value<String?>? descriptionMd,
    Value<String?>? icon,
    Value<String?>? colorToken,
    Value<String>? status,
    Value<bool>? useStatusSections,
    Value<String?>? visibleStatusesJson,
    Value<String?>? filterJson,
    Value<bool>? isMultiwork,
    Value<String?>? ownerMemberId,
    Value<String?>? currentMemberId,
    Value<String?>? currentMemberNickname,
    Value<String>? sortOrder,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int?>? deletedAt,
    Value<int>? rowid,
  }) {
    return ProjectsCompanion(
      id: id ?? this.id,
      areaId: areaId ?? this.areaId,
      name: name ?? this.name,
      descriptionMd: descriptionMd ?? this.descriptionMd,
      icon: icon ?? this.icon,
      colorToken: colorToken ?? this.colorToken,
      status: status ?? this.status,
      useStatusSections: useStatusSections ?? this.useStatusSections,
      visibleStatusesJson: visibleStatusesJson ?? this.visibleStatusesJson,
      filterJson: filterJson ?? this.filterJson,
      isMultiwork: isMultiwork ?? this.isMultiwork,
      ownerMemberId: ownerMemberId ?? this.ownerMemberId,
      currentMemberId: currentMemberId ?? this.currentMemberId,
      currentMemberNickname:
          currentMemberNickname ?? this.currentMemberNickname,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (areaId.present) {
      map['area_id'] = Variable<String>(areaId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (descriptionMd.present) {
      map['description_md'] = Variable<String>(descriptionMd.value);
    }
    if (icon.present) {
      map['icon'] = Variable<String>(icon.value);
    }
    if (colorToken.present) {
      map['color_token'] = Variable<String>(colorToken.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (useStatusSections.present) {
      map['use_status_sections'] = Variable<bool>(useStatusSections.value);
    }
    if (visibleStatusesJson.present) {
      map['visible_statuses_json'] = Variable<String>(
        visibleStatusesJson.value,
      );
    }
    if (filterJson.present) {
      map['filter_json'] = Variable<String>(filterJson.value);
    }
    if (isMultiwork.present) {
      map['is_multiwork'] = Variable<bool>(isMultiwork.value);
    }
    if (ownerMemberId.present) {
      map['owner_member_id'] = Variable<String>(ownerMemberId.value);
    }
    if (currentMemberId.present) {
      map['current_member_id'] = Variable<String>(currentMemberId.value);
    }
    if (currentMemberNickname.present) {
      map['current_member_nickname'] = Variable<String>(
        currentMemberNickname.value,
      );
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<String>(sortOrder.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProjectsCompanion(')
          ..write('id: $id, ')
          ..write('areaId: $areaId, ')
          ..write('name: $name, ')
          ..write('descriptionMd: $descriptionMd, ')
          ..write('icon: $icon, ')
          ..write('colorToken: $colorToken, ')
          ..write('status: $status, ')
          ..write('useStatusSections: $useStatusSections, ')
          ..write('visibleStatusesJson: $visibleStatusesJson, ')
          ..write('filterJson: $filterJson, ')
          ..write('isMultiwork: $isMultiwork, ')
          ..write('ownerMemberId: $ownerMemberId, ')
          ..write('currentMemberId: $currentMemberId, ')
          ..write('currentMemberNickname: $currentMemberNickname, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SectionsTable extends Sections with TableInfo<$SectionsTable, Section> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SectionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _projectIdMeta = const VerificationMeta(
    'projectId',
  );
  @override
  late final GeneratedColumn<String> projectId = GeneratedColumn<String>(
    'project_id',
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
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<String> sortOrder = GeneratedColumn<String>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.string,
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
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    projectId,
    name,
    sortOrder,
    createdAt,
    deletedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sections';
  @override
  VerificationContext validateIntegrity(
    Insertable<Section> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('project_id')) {
      context.handle(
        _projectIdMeta,
        projectId.isAcceptableOrUnknown(data['project_id']!, _projectIdMeta),
      );
    } else if (isInserting) {
      context.missing(_projectIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    } else if (isInserting) {
      context.missing(_sortOrderMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Section map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Section(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      projectId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}project_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sort_order'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
    );
  }

  @override
  $SectionsTable createAlias(String alias) {
    return $SectionsTable(attachedDatabase, alias);
  }
}

class Section extends DataClass implements Insertable<Section> {
  final String id;
  final String projectId;
  final String name;
  final String sortOrder;
  final int createdAt;
  final int? deletedAt;
  const Section({
    required this.id,
    required this.projectId,
    required this.name,
    required this.sortOrder,
    required this.createdAt,
    this.deletedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['project_id'] = Variable<String>(projectId);
    map['name'] = Variable<String>(name);
    map['sort_order'] = Variable<String>(sortOrder);
    map['created_at'] = Variable<int>(createdAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    return map;
  }

  SectionsCompanion toCompanion(bool nullToAbsent) {
    return SectionsCompanion(
      id: Value(id),
      projectId: Value(projectId),
      name: Value(name),
      sortOrder: Value(sortOrder),
      createdAt: Value(createdAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory Section.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Section(
      id: serializer.fromJson<String>(json['id']),
      projectId: serializer.fromJson<String>(json['projectId']),
      name: serializer.fromJson<String>(json['name']),
      sortOrder: serializer.fromJson<String>(json['sortOrder']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'projectId': serializer.toJson<String>(projectId),
      'name': serializer.toJson<String>(name),
      'sortOrder': serializer.toJson<String>(sortOrder),
      'createdAt': serializer.toJson<int>(createdAt),
      'deletedAt': serializer.toJson<int?>(deletedAt),
    };
  }

  Section copyWith({
    String? id,
    String? projectId,
    String? name,
    String? sortOrder,
    int? createdAt,
    Value<int?> deletedAt = const Value.absent(),
  }) => Section(
    id: id ?? this.id,
    projectId: projectId ?? this.projectId,
    name: name ?? this.name,
    sortOrder: sortOrder ?? this.sortOrder,
    createdAt: createdAt ?? this.createdAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  Section copyWithCompanion(SectionsCompanion data) {
    return Section(
      id: data.id.present ? data.id.value : this.id,
      projectId: data.projectId.present ? data.projectId.value : this.projectId,
      name: data.name.present ? data.name.value : this.name,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Section(')
          ..write('id: $id, ')
          ..write('projectId: $projectId, ')
          ..write('name: $name, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAt: $createdAt, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, projectId, name, sortOrder, createdAt, deletedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Section &&
          other.id == this.id &&
          other.projectId == this.projectId &&
          other.name == this.name &&
          other.sortOrder == this.sortOrder &&
          other.createdAt == this.createdAt &&
          other.deletedAt == this.deletedAt);
}

class SectionsCompanion extends UpdateCompanion<Section> {
  final Value<String> id;
  final Value<String> projectId;
  final Value<String> name;
  final Value<String> sortOrder;
  final Value<int> createdAt;
  final Value<int?> deletedAt;
  final Value<int> rowid;
  const SectionsCompanion({
    this.id = const Value.absent(),
    this.projectId = const Value.absent(),
    this.name = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SectionsCompanion.insert({
    required String id,
    required String projectId,
    required String name,
    required String sortOrder,
    required int createdAt,
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       projectId = Value(projectId),
       name = Value(name),
       sortOrder = Value(sortOrder),
       createdAt = Value(createdAt);
  static Insertable<Section> custom({
    Expression<String>? id,
    Expression<String>? projectId,
    Expression<String>? name,
    Expression<String>? sortOrder,
    Expression<int>? createdAt,
    Expression<int>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (projectId != null) 'project_id': projectId,
      if (name != null) 'name': name,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (createdAt != null) 'created_at': createdAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SectionsCompanion copyWith({
    Value<String>? id,
    Value<String>? projectId,
    Value<String>? name,
    Value<String>? sortOrder,
    Value<int>? createdAt,
    Value<int?>? deletedAt,
    Value<int>? rowid,
  }) {
    return SectionsCompanion(
      id: id ?? this.id,
      projectId: projectId ?? this.projectId,
      name: name ?? this.name,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
      deletedAt: deletedAt ?? this.deletedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (projectId.present) {
      map['project_id'] = Variable<String>(projectId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<String>(sortOrder.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SectionsCompanion(')
          ..write('id: $id, ')
          ..write('projectId: $projectId, ')
          ..write('name: $name, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAt: $createdAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TasksTable extends Tasks with TableInfo<$TasksTable, Task> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TasksTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _descriptionMdMeta = const VerificationMeta(
    'descriptionMd',
  );
  @override
  late final GeneratedColumn<String> descriptionMd = GeneratedColumn<String>(
    'description_md',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _areaIdMeta = const VerificationMeta('areaId');
  @override
  late final GeneratedColumn<String> areaId = GeneratedColumn<String>(
    'area_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _projectIdMeta = const VerificationMeta(
    'projectId',
  );
  @override
  late final GeneratedColumn<String> projectId = GeneratedColumn<String>(
    'project_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sectionIdMeta = const VerificationMeta(
    'sectionId',
  );
  @override
  late final GeneratedColumn<String> sectionId = GeneratedColumn<String>(
    'section_id',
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
    requiredDuringInsert: false,
    defaultValue: const Constant('todo'),
  );
  static const VerificationMeta _isImportantMeta = const VerificationMeta(
    'isImportant',
  );
  @override
  late final GeneratedColumn<bool> isImportant = GeneratedColumn<bool>(
    'is_important',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_important" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isUrgentMeta = const VerificationMeta(
    'isUrgent',
  );
  @override
  late final GeneratedColumn<bool> isUrgent = GeneratedColumn<bool>(
    'is_urgent',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_urgent" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _suppressAutoUrgentMeta =
      const VerificationMeta('suppressAutoUrgent');
  @override
  late final GeneratedColumn<bool> suppressAutoUrgent = GeneratedColumn<bool>(
    'suppress_auto_urgent',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("suppress_auto_urgent" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isEventMeta = const VerificationMeta(
    'isEvent',
  );
  @override
  late final GeneratedColumn<bool> isEvent = GeneratedColumn<bool>(
    'is_event',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_event" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _scheduledDateMeta = const VerificationMeta(
    'scheduledDate',
  );
  @override
  late final GeneratedColumn<String> scheduledDate = GeneratedColumn<String>(
    'scheduled_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _scheduledTimeMeta = const VerificationMeta(
    'scheduledTime',
  );
  @override
  late final GeneratedColumn<String> scheduledTime = GeneratedColumn<String>(
    'scheduled_time',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _deadlineMeta = const VerificationMeta(
    'deadline',
  );
  @override
  late final GeneratedColumn<String> deadline = GeneratedColumn<String>(
    'deadline',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _recurrenceJsonMeta = const VerificationMeta(
    'recurrenceJson',
  );
  @override
  late final GeneratedColumn<String> recurrenceJson = GeneratedColumn<String>(
    'recurrence_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _reminderOffsetsJsonMeta =
      const VerificationMeta('reminderOffsetsJson');
  @override
  late final GeneratedColumn<String> reminderOffsetsJson =
      GeneratedColumn<String>(
        'reminder_offsets_json',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _linkedHabitIdMeta = const VerificationMeta(
    'linkedHabitId',
  );
  @override
  late final GeneratedColumn<String> linkedHabitId = GeneratedColumn<String>(
    'linked_habit_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _assigneeMemberIdMeta = const VerificationMeta(
    'assigneeMemberId',
  );
  @override
  late final GeneratedColumn<String> assigneeMemberId = GeneratedColumn<String>(
    'assignee_member_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _creatorMemberIdMeta = const VerificationMeta(
    'creatorMemberId',
  );
  @override
  late final GeneratedColumn<String> creatorMemberId = GeneratedColumn<String>(
    'creator_member_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _completedByMemberIdMeta =
      const VerificationMeta('completedByMemberId');
  @override
  late final GeneratedColumn<String> completedByMemberId =
      GeneratedColumn<String>(
        'completed_by_member_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<String> sortOrder = GeneratedColumn<String>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _completedAtMeta = const VerificationMeta(
    'completedAt',
  );
  @override
  late final GeneratedColumn<int> completedAt = GeneratedColumn<int>(
    'completed_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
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
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    title,
    descriptionMd,
    areaId,
    projectId,
    sectionId,
    status,
    isImportant,
    isUrgent,
    suppressAutoUrgent,
    isEvent,
    scheduledDate,
    scheduledTime,
    deadline,
    recurrenceJson,
    reminderOffsetsJson,
    linkedHabitId,
    assigneeMemberId,
    creatorMemberId,
    completedByMemberId,
    sortOrder,
    completedAt,
    createdAt,
    updatedAt,
    deletedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'tasks';
  @override
  VerificationContext validateIntegrity(
    Insertable<Task> instance, {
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
    if (data.containsKey('description_md')) {
      context.handle(
        _descriptionMdMeta,
        descriptionMd.isAcceptableOrUnknown(
          data['description_md']!,
          _descriptionMdMeta,
        ),
      );
    }
    if (data.containsKey('area_id')) {
      context.handle(
        _areaIdMeta,
        areaId.isAcceptableOrUnknown(data['area_id']!, _areaIdMeta),
      );
    }
    if (data.containsKey('project_id')) {
      context.handle(
        _projectIdMeta,
        projectId.isAcceptableOrUnknown(data['project_id']!, _projectIdMeta),
      );
    }
    if (data.containsKey('section_id')) {
      context.handle(
        _sectionIdMeta,
        sectionId.isAcceptableOrUnknown(data['section_id']!, _sectionIdMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('is_important')) {
      context.handle(
        _isImportantMeta,
        isImportant.isAcceptableOrUnknown(
          data['is_important']!,
          _isImportantMeta,
        ),
      );
    }
    if (data.containsKey('is_urgent')) {
      context.handle(
        _isUrgentMeta,
        isUrgent.isAcceptableOrUnknown(data['is_urgent']!, _isUrgentMeta),
      );
    }
    if (data.containsKey('suppress_auto_urgent')) {
      context.handle(
        _suppressAutoUrgentMeta,
        suppressAutoUrgent.isAcceptableOrUnknown(
          data['suppress_auto_urgent']!,
          _suppressAutoUrgentMeta,
        ),
      );
    }
    if (data.containsKey('is_event')) {
      context.handle(
        _isEventMeta,
        isEvent.isAcceptableOrUnknown(data['is_event']!, _isEventMeta),
      );
    }
    if (data.containsKey('scheduled_date')) {
      context.handle(
        _scheduledDateMeta,
        scheduledDate.isAcceptableOrUnknown(
          data['scheduled_date']!,
          _scheduledDateMeta,
        ),
      );
    }
    if (data.containsKey('scheduled_time')) {
      context.handle(
        _scheduledTimeMeta,
        scheduledTime.isAcceptableOrUnknown(
          data['scheduled_time']!,
          _scheduledTimeMeta,
        ),
      );
    }
    if (data.containsKey('deadline')) {
      context.handle(
        _deadlineMeta,
        deadline.isAcceptableOrUnknown(data['deadline']!, _deadlineMeta),
      );
    }
    if (data.containsKey('recurrence_json')) {
      context.handle(
        _recurrenceJsonMeta,
        recurrenceJson.isAcceptableOrUnknown(
          data['recurrence_json']!,
          _recurrenceJsonMeta,
        ),
      );
    }
    if (data.containsKey('reminder_offsets_json')) {
      context.handle(
        _reminderOffsetsJsonMeta,
        reminderOffsetsJson.isAcceptableOrUnknown(
          data['reminder_offsets_json']!,
          _reminderOffsetsJsonMeta,
        ),
      );
    }
    if (data.containsKey('linked_habit_id')) {
      context.handle(
        _linkedHabitIdMeta,
        linkedHabitId.isAcceptableOrUnknown(
          data['linked_habit_id']!,
          _linkedHabitIdMeta,
        ),
      );
    }
    if (data.containsKey('assignee_member_id')) {
      context.handle(
        _assigneeMemberIdMeta,
        assigneeMemberId.isAcceptableOrUnknown(
          data['assignee_member_id']!,
          _assigneeMemberIdMeta,
        ),
      );
    }
    if (data.containsKey('creator_member_id')) {
      context.handle(
        _creatorMemberIdMeta,
        creatorMemberId.isAcceptableOrUnknown(
          data['creator_member_id']!,
          _creatorMemberIdMeta,
        ),
      );
    }
    if (data.containsKey('completed_by_member_id')) {
      context.handle(
        _completedByMemberIdMeta,
        completedByMemberId.isAcceptableOrUnknown(
          data['completed_by_member_id']!,
          _completedByMemberIdMeta,
        ),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    } else if (isInserting) {
      context.missing(_sortOrderMeta);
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
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Task map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Task(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      descriptionMd: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description_md'],
      ),
      areaId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}area_id'],
      ),
      projectId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}project_id'],
      ),
      sectionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}section_id'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      isImportant: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_important'],
      )!,
      isUrgent: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_urgent'],
      )!,
      suppressAutoUrgent: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}suppress_auto_urgent'],
      )!,
      isEvent: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_event'],
      )!,
      scheduledDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}scheduled_date'],
      ),
      scheduledTime: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}scheduled_time'],
      ),
      deadline: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}deadline'],
      ),
      recurrenceJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}recurrence_json'],
      ),
      reminderOffsetsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reminder_offsets_json'],
      ),
      linkedHabitId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}linked_habit_id'],
      ),
      assigneeMemberId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}assignee_member_id'],
      ),
      creatorMemberId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}creator_member_id'],
      ),
      completedByMemberId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}completed_by_member_id'],
      ),
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sort_order'],
      )!,
      completedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}completed_at'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
    );
  }

  @override
  $TasksTable createAlias(String alias) {
    return $TasksTable(attachedDatabase, alias);
  }
}

class Task extends DataClass implements Insertable<Task> {
  final String id;
  final String title;
  final String? descriptionMd;
  final String? areaId;
  final String? projectId;
  final String? sectionId;
  final String status;
  final bool isImportant;
  final bool isUrgent;
  final bool suppressAutoUrgent;
  final bool isEvent;
  final String? scheduledDate;
  final String? scheduledTime;
  final String? deadline;
  final String? recurrenceJson;
  final String? reminderOffsetsJson;
  final String? linkedHabitId;
  final String? assigneeMemberId;
  final String? creatorMemberId;
  final String? completedByMemberId;
  final String sortOrder;
  final int? completedAt;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;
  const Task({
    required this.id,
    required this.title,
    this.descriptionMd,
    this.areaId,
    this.projectId,
    this.sectionId,
    required this.status,
    required this.isImportant,
    required this.isUrgent,
    required this.suppressAutoUrgent,
    required this.isEvent,
    this.scheduledDate,
    this.scheduledTime,
    this.deadline,
    this.recurrenceJson,
    this.reminderOffsetsJson,
    this.linkedHabitId,
    this.assigneeMemberId,
    this.creatorMemberId,
    this.completedByMemberId,
    required this.sortOrder,
    this.completedAt,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['title'] = Variable<String>(title);
    if (!nullToAbsent || descriptionMd != null) {
      map['description_md'] = Variable<String>(descriptionMd);
    }
    if (!nullToAbsent || areaId != null) {
      map['area_id'] = Variable<String>(areaId);
    }
    if (!nullToAbsent || projectId != null) {
      map['project_id'] = Variable<String>(projectId);
    }
    if (!nullToAbsent || sectionId != null) {
      map['section_id'] = Variable<String>(sectionId);
    }
    map['status'] = Variable<String>(status);
    map['is_important'] = Variable<bool>(isImportant);
    map['is_urgent'] = Variable<bool>(isUrgent);
    map['suppress_auto_urgent'] = Variable<bool>(suppressAutoUrgent);
    map['is_event'] = Variable<bool>(isEvent);
    if (!nullToAbsent || scheduledDate != null) {
      map['scheduled_date'] = Variable<String>(scheduledDate);
    }
    if (!nullToAbsent || scheduledTime != null) {
      map['scheduled_time'] = Variable<String>(scheduledTime);
    }
    if (!nullToAbsent || deadline != null) {
      map['deadline'] = Variable<String>(deadline);
    }
    if (!nullToAbsent || recurrenceJson != null) {
      map['recurrence_json'] = Variable<String>(recurrenceJson);
    }
    if (!nullToAbsent || reminderOffsetsJson != null) {
      map['reminder_offsets_json'] = Variable<String>(reminderOffsetsJson);
    }
    if (!nullToAbsent || linkedHabitId != null) {
      map['linked_habit_id'] = Variable<String>(linkedHabitId);
    }
    if (!nullToAbsent || assigneeMemberId != null) {
      map['assignee_member_id'] = Variable<String>(assigneeMemberId);
    }
    if (!nullToAbsent || creatorMemberId != null) {
      map['creator_member_id'] = Variable<String>(creatorMemberId);
    }
    if (!nullToAbsent || completedByMemberId != null) {
      map['completed_by_member_id'] = Variable<String>(completedByMemberId);
    }
    map['sort_order'] = Variable<String>(sortOrder);
    if (!nullToAbsent || completedAt != null) {
      map['completed_at'] = Variable<int>(completedAt);
    }
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    return map;
  }

  TasksCompanion toCompanion(bool nullToAbsent) {
    return TasksCompanion(
      id: Value(id),
      title: Value(title),
      descriptionMd: descriptionMd == null && nullToAbsent
          ? const Value.absent()
          : Value(descriptionMd),
      areaId: areaId == null && nullToAbsent
          ? const Value.absent()
          : Value(areaId),
      projectId: projectId == null && nullToAbsent
          ? const Value.absent()
          : Value(projectId),
      sectionId: sectionId == null && nullToAbsent
          ? const Value.absent()
          : Value(sectionId),
      status: Value(status),
      isImportant: Value(isImportant),
      isUrgent: Value(isUrgent),
      suppressAutoUrgent: Value(suppressAutoUrgent),
      isEvent: Value(isEvent),
      scheduledDate: scheduledDate == null && nullToAbsent
          ? const Value.absent()
          : Value(scheduledDate),
      scheduledTime: scheduledTime == null && nullToAbsent
          ? const Value.absent()
          : Value(scheduledTime),
      deadline: deadline == null && nullToAbsent
          ? const Value.absent()
          : Value(deadline),
      recurrenceJson: recurrenceJson == null && nullToAbsent
          ? const Value.absent()
          : Value(recurrenceJson),
      reminderOffsetsJson: reminderOffsetsJson == null && nullToAbsent
          ? const Value.absent()
          : Value(reminderOffsetsJson),
      linkedHabitId: linkedHabitId == null && nullToAbsent
          ? const Value.absent()
          : Value(linkedHabitId),
      assigneeMemberId: assigneeMemberId == null && nullToAbsent
          ? const Value.absent()
          : Value(assigneeMemberId),
      creatorMemberId: creatorMemberId == null && nullToAbsent
          ? const Value.absent()
          : Value(creatorMemberId),
      completedByMemberId: completedByMemberId == null && nullToAbsent
          ? const Value.absent()
          : Value(completedByMemberId),
      sortOrder: Value(sortOrder),
      completedAt: completedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(completedAt),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory Task.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Task(
      id: serializer.fromJson<String>(json['id']),
      title: serializer.fromJson<String>(json['title']),
      descriptionMd: serializer.fromJson<String?>(json['descriptionMd']),
      areaId: serializer.fromJson<String?>(json['areaId']),
      projectId: serializer.fromJson<String?>(json['projectId']),
      sectionId: serializer.fromJson<String?>(json['sectionId']),
      status: serializer.fromJson<String>(json['status']),
      isImportant: serializer.fromJson<bool>(json['isImportant']),
      isUrgent: serializer.fromJson<bool>(json['isUrgent']),
      suppressAutoUrgent: serializer.fromJson<bool>(json['suppressAutoUrgent']),
      isEvent: serializer.fromJson<bool>(json['isEvent']),
      scheduledDate: serializer.fromJson<String?>(json['scheduledDate']),
      scheduledTime: serializer.fromJson<String?>(json['scheduledTime']),
      deadline: serializer.fromJson<String?>(json['deadline']),
      recurrenceJson: serializer.fromJson<String?>(json['recurrenceJson']),
      reminderOffsetsJson: serializer.fromJson<String?>(
        json['reminderOffsetsJson'],
      ),
      linkedHabitId: serializer.fromJson<String?>(json['linkedHabitId']),
      assigneeMemberId: serializer.fromJson<String?>(json['assigneeMemberId']),
      creatorMemberId: serializer.fromJson<String?>(json['creatorMemberId']),
      completedByMemberId: serializer.fromJson<String?>(
        json['completedByMemberId'],
      ),
      sortOrder: serializer.fromJson<String>(json['sortOrder']),
      completedAt: serializer.fromJson<int?>(json['completedAt']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'title': serializer.toJson<String>(title),
      'descriptionMd': serializer.toJson<String?>(descriptionMd),
      'areaId': serializer.toJson<String?>(areaId),
      'projectId': serializer.toJson<String?>(projectId),
      'sectionId': serializer.toJson<String?>(sectionId),
      'status': serializer.toJson<String>(status),
      'isImportant': serializer.toJson<bool>(isImportant),
      'isUrgent': serializer.toJson<bool>(isUrgent),
      'suppressAutoUrgent': serializer.toJson<bool>(suppressAutoUrgent),
      'isEvent': serializer.toJson<bool>(isEvent),
      'scheduledDate': serializer.toJson<String?>(scheduledDate),
      'scheduledTime': serializer.toJson<String?>(scheduledTime),
      'deadline': serializer.toJson<String?>(deadline),
      'recurrenceJson': serializer.toJson<String?>(recurrenceJson),
      'reminderOffsetsJson': serializer.toJson<String?>(reminderOffsetsJson),
      'linkedHabitId': serializer.toJson<String?>(linkedHabitId),
      'assigneeMemberId': serializer.toJson<String?>(assigneeMemberId),
      'creatorMemberId': serializer.toJson<String?>(creatorMemberId),
      'completedByMemberId': serializer.toJson<String?>(completedByMemberId),
      'sortOrder': serializer.toJson<String>(sortOrder),
      'completedAt': serializer.toJson<int?>(completedAt),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
      'deletedAt': serializer.toJson<int?>(deletedAt),
    };
  }

  Task copyWith({
    String? id,
    String? title,
    Value<String?> descriptionMd = const Value.absent(),
    Value<String?> areaId = const Value.absent(),
    Value<String?> projectId = const Value.absent(),
    Value<String?> sectionId = const Value.absent(),
    String? status,
    bool? isImportant,
    bool? isUrgent,
    bool? suppressAutoUrgent,
    bool? isEvent,
    Value<String?> scheduledDate = const Value.absent(),
    Value<String?> scheduledTime = const Value.absent(),
    Value<String?> deadline = const Value.absent(),
    Value<String?> recurrenceJson = const Value.absent(),
    Value<String?> reminderOffsetsJson = const Value.absent(),
    Value<String?> linkedHabitId = const Value.absent(),
    Value<String?> assigneeMemberId = const Value.absent(),
    Value<String?> creatorMemberId = const Value.absent(),
    Value<String?> completedByMemberId = const Value.absent(),
    String? sortOrder,
    Value<int?> completedAt = const Value.absent(),
    int? createdAt,
    int? updatedAt,
    Value<int?> deletedAt = const Value.absent(),
  }) => Task(
    id: id ?? this.id,
    title: title ?? this.title,
    descriptionMd: descriptionMd.present
        ? descriptionMd.value
        : this.descriptionMd,
    areaId: areaId.present ? areaId.value : this.areaId,
    projectId: projectId.present ? projectId.value : this.projectId,
    sectionId: sectionId.present ? sectionId.value : this.sectionId,
    status: status ?? this.status,
    isImportant: isImportant ?? this.isImportant,
    isUrgent: isUrgent ?? this.isUrgent,
    suppressAutoUrgent: suppressAutoUrgent ?? this.suppressAutoUrgent,
    isEvent: isEvent ?? this.isEvent,
    scheduledDate: scheduledDate.present
        ? scheduledDate.value
        : this.scheduledDate,
    scheduledTime: scheduledTime.present
        ? scheduledTime.value
        : this.scheduledTime,
    deadline: deadline.present ? deadline.value : this.deadline,
    recurrenceJson: recurrenceJson.present
        ? recurrenceJson.value
        : this.recurrenceJson,
    reminderOffsetsJson: reminderOffsetsJson.present
        ? reminderOffsetsJson.value
        : this.reminderOffsetsJson,
    linkedHabitId: linkedHabitId.present
        ? linkedHabitId.value
        : this.linkedHabitId,
    assigneeMemberId: assigneeMemberId.present
        ? assigneeMemberId.value
        : this.assigneeMemberId,
    creatorMemberId: creatorMemberId.present
        ? creatorMemberId.value
        : this.creatorMemberId,
    completedByMemberId: completedByMemberId.present
        ? completedByMemberId.value
        : this.completedByMemberId,
    sortOrder: sortOrder ?? this.sortOrder,
    completedAt: completedAt.present ? completedAt.value : this.completedAt,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  Task copyWithCompanion(TasksCompanion data) {
    return Task(
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      descriptionMd: data.descriptionMd.present
          ? data.descriptionMd.value
          : this.descriptionMd,
      areaId: data.areaId.present ? data.areaId.value : this.areaId,
      projectId: data.projectId.present ? data.projectId.value : this.projectId,
      sectionId: data.sectionId.present ? data.sectionId.value : this.sectionId,
      status: data.status.present ? data.status.value : this.status,
      isImportant: data.isImportant.present
          ? data.isImportant.value
          : this.isImportant,
      isUrgent: data.isUrgent.present ? data.isUrgent.value : this.isUrgent,
      suppressAutoUrgent: data.suppressAutoUrgent.present
          ? data.suppressAutoUrgent.value
          : this.suppressAutoUrgent,
      isEvent: data.isEvent.present ? data.isEvent.value : this.isEvent,
      scheduledDate: data.scheduledDate.present
          ? data.scheduledDate.value
          : this.scheduledDate,
      scheduledTime: data.scheduledTime.present
          ? data.scheduledTime.value
          : this.scheduledTime,
      deadline: data.deadline.present ? data.deadline.value : this.deadline,
      recurrenceJson: data.recurrenceJson.present
          ? data.recurrenceJson.value
          : this.recurrenceJson,
      reminderOffsetsJson: data.reminderOffsetsJson.present
          ? data.reminderOffsetsJson.value
          : this.reminderOffsetsJson,
      linkedHabitId: data.linkedHabitId.present
          ? data.linkedHabitId.value
          : this.linkedHabitId,
      assigneeMemberId: data.assigneeMemberId.present
          ? data.assigneeMemberId.value
          : this.assigneeMemberId,
      creatorMemberId: data.creatorMemberId.present
          ? data.creatorMemberId.value
          : this.creatorMemberId,
      completedByMemberId: data.completedByMemberId.present
          ? data.completedByMemberId.value
          : this.completedByMemberId,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      completedAt: data.completedAt.present
          ? data.completedAt.value
          : this.completedAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Task(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('descriptionMd: $descriptionMd, ')
          ..write('areaId: $areaId, ')
          ..write('projectId: $projectId, ')
          ..write('sectionId: $sectionId, ')
          ..write('status: $status, ')
          ..write('isImportant: $isImportant, ')
          ..write('isUrgent: $isUrgent, ')
          ..write('suppressAutoUrgent: $suppressAutoUrgent, ')
          ..write('isEvent: $isEvent, ')
          ..write('scheduledDate: $scheduledDate, ')
          ..write('scheduledTime: $scheduledTime, ')
          ..write('deadline: $deadline, ')
          ..write('recurrenceJson: $recurrenceJson, ')
          ..write('reminderOffsetsJson: $reminderOffsetsJson, ')
          ..write('linkedHabitId: $linkedHabitId, ')
          ..write('assigneeMemberId: $assigneeMemberId, ')
          ..write('creatorMemberId: $creatorMemberId, ')
          ..write('completedByMemberId: $completedByMemberId, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('completedAt: $completedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    title,
    descriptionMd,
    areaId,
    projectId,
    sectionId,
    status,
    isImportant,
    isUrgent,
    suppressAutoUrgent,
    isEvent,
    scheduledDate,
    scheduledTime,
    deadline,
    recurrenceJson,
    reminderOffsetsJson,
    linkedHabitId,
    assigneeMemberId,
    creatorMemberId,
    completedByMemberId,
    sortOrder,
    completedAt,
    createdAt,
    updatedAt,
    deletedAt,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Task &&
          other.id == this.id &&
          other.title == this.title &&
          other.descriptionMd == this.descriptionMd &&
          other.areaId == this.areaId &&
          other.projectId == this.projectId &&
          other.sectionId == this.sectionId &&
          other.status == this.status &&
          other.isImportant == this.isImportant &&
          other.isUrgent == this.isUrgent &&
          other.suppressAutoUrgent == this.suppressAutoUrgent &&
          other.isEvent == this.isEvent &&
          other.scheduledDate == this.scheduledDate &&
          other.scheduledTime == this.scheduledTime &&
          other.deadline == this.deadline &&
          other.recurrenceJson == this.recurrenceJson &&
          other.reminderOffsetsJson == this.reminderOffsetsJson &&
          other.linkedHabitId == this.linkedHabitId &&
          other.assigneeMemberId == this.assigneeMemberId &&
          other.creatorMemberId == this.creatorMemberId &&
          other.completedByMemberId == this.completedByMemberId &&
          other.sortOrder == this.sortOrder &&
          other.completedAt == this.completedAt &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt);
}

class TasksCompanion extends UpdateCompanion<Task> {
  final Value<String> id;
  final Value<String> title;
  final Value<String?> descriptionMd;
  final Value<String?> areaId;
  final Value<String?> projectId;
  final Value<String?> sectionId;
  final Value<String> status;
  final Value<bool> isImportant;
  final Value<bool> isUrgent;
  final Value<bool> suppressAutoUrgent;
  final Value<bool> isEvent;
  final Value<String?> scheduledDate;
  final Value<String?> scheduledTime;
  final Value<String?> deadline;
  final Value<String?> recurrenceJson;
  final Value<String?> reminderOffsetsJson;
  final Value<String?> linkedHabitId;
  final Value<String?> assigneeMemberId;
  final Value<String?> creatorMemberId;
  final Value<String?> completedByMemberId;
  final Value<String> sortOrder;
  final Value<int?> completedAt;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int?> deletedAt;
  final Value<int> rowid;
  const TasksCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.descriptionMd = const Value.absent(),
    this.areaId = const Value.absent(),
    this.projectId = const Value.absent(),
    this.sectionId = const Value.absent(),
    this.status = const Value.absent(),
    this.isImportant = const Value.absent(),
    this.isUrgent = const Value.absent(),
    this.suppressAutoUrgent = const Value.absent(),
    this.isEvent = const Value.absent(),
    this.scheduledDate = const Value.absent(),
    this.scheduledTime = const Value.absent(),
    this.deadline = const Value.absent(),
    this.recurrenceJson = const Value.absent(),
    this.reminderOffsetsJson = const Value.absent(),
    this.linkedHabitId = const Value.absent(),
    this.assigneeMemberId = const Value.absent(),
    this.creatorMemberId = const Value.absent(),
    this.completedByMemberId = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TasksCompanion.insert({
    required String id,
    required String title,
    this.descriptionMd = const Value.absent(),
    this.areaId = const Value.absent(),
    this.projectId = const Value.absent(),
    this.sectionId = const Value.absent(),
    this.status = const Value.absent(),
    this.isImportant = const Value.absent(),
    this.isUrgent = const Value.absent(),
    this.suppressAutoUrgent = const Value.absent(),
    this.isEvent = const Value.absent(),
    this.scheduledDate = const Value.absent(),
    this.scheduledTime = const Value.absent(),
    this.deadline = const Value.absent(),
    this.recurrenceJson = const Value.absent(),
    this.reminderOffsetsJson = const Value.absent(),
    this.linkedHabitId = const Value.absent(),
    this.assigneeMemberId = const Value.absent(),
    this.creatorMemberId = const Value.absent(),
    this.completedByMemberId = const Value.absent(),
    required String sortOrder,
    this.completedAt = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       title = Value(title),
       sortOrder = Value(sortOrder),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<Task> custom({
    Expression<String>? id,
    Expression<String>? title,
    Expression<String>? descriptionMd,
    Expression<String>? areaId,
    Expression<String>? projectId,
    Expression<String>? sectionId,
    Expression<String>? status,
    Expression<bool>? isImportant,
    Expression<bool>? isUrgent,
    Expression<bool>? suppressAutoUrgent,
    Expression<bool>? isEvent,
    Expression<String>? scheduledDate,
    Expression<String>? scheduledTime,
    Expression<String>? deadline,
    Expression<String>? recurrenceJson,
    Expression<String>? reminderOffsetsJson,
    Expression<String>? linkedHabitId,
    Expression<String>? assigneeMemberId,
    Expression<String>? creatorMemberId,
    Expression<String>? completedByMemberId,
    Expression<String>? sortOrder,
    Expression<int>? completedAt,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (descriptionMd != null) 'description_md': descriptionMd,
      if (areaId != null) 'area_id': areaId,
      if (projectId != null) 'project_id': projectId,
      if (sectionId != null) 'section_id': sectionId,
      if (status != null) 'status': status,
      if (isImportant != null) 'is_important': isImportant,
      if (isUrgent != null) 'is_urgent': isUrgent,
      if (suppressAutoUrgent != null)
        'suppress_auto_urgent': suppressAutoUrgent,
      if (isEvent != null) 'is_event': isEvent,
      if (scheduledDate != null) 'scheduled_date': scheduledDate,
      if (scheduledTime != null) 'scheduled_time': scheduledTime,
      if (deadline != null) 'deadline': deadline,
      if (recurrenceJson != null) 'recurrence_json': recurrenceJson,
      if (reminderOffsetsJson != null)
        'reminder_offsets_json': reminderOffsetsJson,
      if (linkedHabitId != null) 'linked_habit_id': linkedHabitId,
      if (assigneeMemberId != null) 'assignee_member_id': assigneeMemberId,
      if (creatorMemberId != null) 'creator_member_id': creatorMemberId,
      if (completedByMemberId != null)
        'completed_by_member_id': completedByMemberId,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (completedAt != null) 'completed_at': completedAt,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TasksCompanion copyWith({
    Value<String>? id,
    Value<String>? title,
    Value<String?>? descriptionMd,
    Value<String?>? areaId,
    Value<String?>? projectId,
    Value<String?>? sectionId,
    Value<String>? status,
    Value<bool>? isImportant,
    Value<bool>? isUrgent,
    Value<bool>? suppressAutoUrgent,
    Value<bool>? isEvent,
    Value<String?>? scheduledDate,
    Value<String?>? scheduledTime,
    Value<String?>? deadline,
    Value<String?>? recurrenceJson,
    Value<String?>? reminderOffsetsJson,
    Value<String?>? linkedHabitId,
    Value<String?>? assigneeMemberId,
    Value<String?>? creatorMemberId,
    Value<String?>? completedByMemberId,
    Value<String>? sortOrder,
    Value<int?>? completedAt,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int?>? deletedAt,
    Value<int>? rowid,
  }) {
    return TasksCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      descriptionMd: descriptionMd ?? this.descriptionMd,
      areaId: areaId ?? this.areaId,
      projectId: projectId ?? this.projectId,
      sectionId: sectionId ?? this.sectionId,
      status: status ?? this.status,
      isImportant: isImportant ?? this.isImportant,
      isUrgent: isUrgent ?? this.isUrgent,
      suppressAutoUrgent: suppressAutoUrgent ?? this.suppressAutoUrgent,
      isEvent: isEvent ?? this.isEvent,
      scheduledDate: scheduledDate ?? this.scheduledDate,
      scheduledTime: scheduledTime ?? this.scheduledTime,
      deadline: deadline ?? this.deadline,
      recurrenceJson: recurrenceJson ?? this.recurrenceJson,
      reminderOffsetsJson: reminderOffsetsJson ?? this.reminderOffsetsJson,
      linkedHabitId: linkedHabitId ?? this.linkedHabitId,
      assigneeMemberId: assigneeMemberId ?? this.assigneeMemberId,
      creatorMemberId: creatorMemberId ?? this.creatorMemberId,
      completedByMemberId: completedByMemberId ?? this.completedByMemberId,
      sortOrder: sortOrder ?? this.sortOrder,
      completedAt: completedAt ?? this.completedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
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
    if (descriptionMd.present) {
      map['description_md'] = Variable<String>(descriptionMd.value);
    }
    if (areaId.present) {
      map['area_id'] = Variable<String>(areaId.value);
    }
    if (projectId.present) {
      map['project_id'] = Variable<String>(projectId.value);
    }
    if (sectionId.present) {
      map['section_id'] = Variable<String>(sectionId.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (isImportant.present) {
      map['is_important'] = Variable<bool>(isImportant.value);
    }
    if (isUrgent.present) {
      map['is_urgent'] = Variable<bool>(isUrgent.value);
    }
    if (suppressAutoUrgent.present) {
      map['suppress_auto_urgent'] = Variable<bool>(suppressAutoUrgent.value);
    }
    if (isEvent.present) {
      map['is_event'] = Variable<bool>(isEvent.value);
    }
    if (scheduledDate.present) {
      map['scheduled_date'] = Variable<String>(scheduledDate.value);
    }
    if (scheduledTime.present) {
      map['scheduled_time'] = Variable<String>(scheduledTime.value);
    }
    if (deadline.present) {
      map['deadline'] = Variable<String>(deadline.value);
    }
    if (recurrenceJson.present) {
      map['recurrence_json'] = Variable<String>(recurrenceJson.value);
    }
    if (reminderOffsetsJson.present) {
      map['reminder_offsets_json'] = Variable<String>(
        reminderOffsetsJson.value,
      );
    }
    if (linkedHabitId.present) {
      map['linked_habit_id'] = Variable<String>(linkedHabitId.value);
    }
    if (assigneeMemberId.present) {
      map['assignee_member_id'] = Variable<String>(assigneeMemberId.value);
    }
    if (creatorMemberId.present) {
      map['creator_member_id'] = Variable<String>(creatorMemberId.value);
    }
    if (completedByMemberId.present) {
      map['completed_by_member_id'] = Variable<String>(
        completedByMemberId.value,
      );
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<String>(sortOrder.value);
    }
    if (completedAt.present) {
      map['completed_at'] = Variable<int>(completedAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TasksCompanion(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('descriptionMd: $descriptionMd, ')
          ..write('areaId: $areaId, ')
          ..write('projectId: $projectId, ')
          ..write('sectionId: $sectionId, ')
          ..write('status: $status, ')
          ..write('isImportant: $isImportant, ')
          ..write('isUrgent: $isUrgent, ')
          ..write('suppressAutoUrgent: $suppressAutoUrgent, ')
          ..write('isEvent: $isEvent, ')
          ..write('scheduledDate: $scheduledDate, ')
          ..write('scheduledTime: $scheduledTime, ')
          ..write('deadline: $deadline, ')
          ..write('recurrenceJson: $recurrenceJson, ')
          ..write('reminderOffsetsJson: $reminderOffsetsJson, ')
          ..write('linkedHabitId: $linkedHabitId, ')
          ..write('assigneeMemberId: $assigneeMemberId, ')
          ..write('creatorMemberId: $creatorMemberId, ')
          ..write('completedByMemberId: $completedByMemberId, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('completedAt: $completedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SubtasksTable extends Subtasks with TableInfo<$SubtasksTable, Subtask> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SubtasksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _taskIdMeta = const VerificationMeta('taskId');
  @override
  late final GeneratedColumn<String> taskId = GeneratedColumn<String>(
    'task_id',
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
  static const VerificationMeta _isDoneMeta = const VerificationMeta('isDone');
  @override
  late final GeneratedColumn<bool> isDone = GeneratedColumn<bool>(
    'is_done',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_done" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<String> sortOrder = GeneratedColumn<String>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.string,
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
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    taskId,
    title,
    isDone,
    sortOrder,
    createdAt,
    deletedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'subtasks';
  @override
  VerificationContext validateIntegrity(
    Insertable<Subtask> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('task_id')) {
      context.handle(
        _taskIdMeta,
        taskId.isAcceptableOrUnknown(data['task_id']!, _taskIdMeta),
      );
    } else if (isInserting) {
      context.missing(_taskIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('is_done')) {
      context.handle(
        _isDoneMeta,
        isDone.isAcceptableOrUnknown(data['is_done']!, _isDoneMeta),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    } else if (isInserting) {
      context.missing(_sortOrderMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Subtask map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Subtask(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      taskId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}task_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      isDone: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_done'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sort_order'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
    );
  }

  @override
  $SubtasksTable createAlias(String alias) {
    return $SubtasksTable(attachedDatabase, alias);
  }
}

class Subtask extends DataClass implements Insertable<Subtask> {
  final String id;
  final String taskId;
  final String title;
  final bool isDone;
  final String sortOrder;
  final int createdAt;
  final int? deletedAt;
  const Subtask({
    required this.id,
    required this.taskId,
    required this.title,
    required this.isDone,
    required this.sortOrder,
    required this.createdAt,
    this.deletedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['task_id'] = Variable<String>(taskId);
    map['title'] = Variable<String>(title);
    map['is_done'] = Variable<bool>(isDone);
    map['sort_order'] = Variable<String>(sortOrder);
    map['created_at'] = Variable<int>(createdAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    return map;
  }

  SubtasksCompanion toCompanion(bool nullToAbsent) {
    return SubtasksCompanion(
      id: Value(id),
      taskId: Value(taskId),
      title: Value(title),
      isDone: Value(isDone),
      sortOrder: Value(sortOrder),
      createdAt: Value(createdAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory Subtask.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Subtask(
      id: serializer.fromJson<String>(json['id']),
      taskId: serializer.fromJson<String>(json['taskId']),
      title: serializer.fromJson<String>(json['title']),
      isDone: serializer.fromJson<bool>(json['isDone']),
      sortOrder: serializer.fromJson<String>(json['sortOrder']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'taskId': serializer.toJson<String>(taskId),
      'title': serializer.toJson<String>(title),
      'isDone': serializer.toJson<bool>(isDone),
      'sortOrder': serializer.toJson<String>(sortOrder),
      'createdAt': serializer.toJson<int>(createdAt),
      'deletedAt': serializer.toJson<int?>(deletedAt),
    };
  }

  Subtask copyWith({
    String? id,
    String? taskId,
    String? title,
    bool? isDone,
    String? sortOrder,
    int? createdAt,
    Value<int?> deletedAt = const Value.absent(),
  }) => Subtask(
    id: id ?? this.id,
    taskId: taskId ?? this.taskId,
    title: title ?? this.title,
    isDone: isDone ?? this.isDone,
    sortOrder: sortOrder ?? this.sortOrder,
    createdAt: createdAt ?? this.createdAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  Subtask copyWithCompanion(SubtasksCompanion data) {
    return Subtask(
      id: data.id.present ? data.id.value : this.id,
      taskId: data.taskId.present ? data.taskId.value : this.taskId,
      title: data.title.present ? data.title.value : this.title,
      isDone: data.isDone.present ? data.isDone.value : this.isDone,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Subtask(')
          ..write('id: $id, ')
          ..write('taskId: $taskId, ')
          ..write('title: $title, ')
          ..write('isDone: $isDone, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAt: $createdAt, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, taskId, title, isDone, sortOrder, createdAt, deletedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Subtask &&
          other.id == this.id &&
          other.taskId == this.taskId &&
          other.title == this.title &&
          other.isDone == this.isDone &&
          other.sortOrder == this.sortOrder &&
          other.createdAt == this.createdAt &&
          other.deletedAt == this.deletedAt);
}

class SubtasksCompanion extends UpdateCompanion<Subtask> {
  final Value<String> id;
  final Value<String> taskId;
  final Value<String> title;
  final Value<bool> isDone;
  final Value<String> sortOrder;
  final Value<int> createdAt;
  final Value<int?> deletedAt;
  final Value<int> rowid;
  const SubtasksCompanion({
    this.id = const Value.absent(),
    this.taskId = const Value.absent(),
    this.title = const Value.absent(),
    this.isDone = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SubtasksCompanion.insert({
    required String id,
    required String taskId,
    required String title,
    this.isDone = const Value.absent(),
    required String sortOrder,
    required int createdAt,
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       taskId = Value(taskId),
       title = Value(title),
       sortOrder = Value(sortOrder),
       createdAt = Value(createdAt);
  static Insertable<Subtask> custom({
    Expression<String>? id,
    Expression<String>? taskId,
    Expression<String>? title,
    Expression<bool>? isDone,
    Expression<String>? sortOrder,
    Expression<int>? createdAt,
    Expression<int>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (taskId != null) 'task_id': taskId,
      if (title != null) 'title': title,
      if (isDone != null) 'is_done': isDone,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (createdAt != null) 'created_at': createdAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SubtasksCompanion copyWith({
    Value<String>? id,
    Value<String>? taskId,
    Value<String>? title,
    Value<bool>? isDone,
    Value<String>? sortOrder,
    Value<int>? createdAt,
    Value<int?>? deletedAt,
    Value<int>? rowid,
  }) {
    return SubtasksCompanion(
      id: id ?? this.id,
      taskId: taskId ?? this.taskId,
      title: title ?? this.title,
      isDone: isDone ?? this.isDone,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
      deletedAt: deletedAt ?? this.deletedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (taskId.present) {
      map['task_id'] = Variable<String>(taskId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (isDone.present) {
      map['is_done'] = Variable<bool>(isDone.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<String>(sortOrder.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SubtasksCompanion(')
          ..write('id: $id, ')
          ..write('taskId: $taskId, ')
          ..write('title: $title, ')
          ..write('isDone: $isDone, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAt: $createdAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TaskTagsTable extends TaskTags with TableInfo<$TaskTagsTable, TaskTag> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TaskTagsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _taskIdMeta = const VerificationMeta('taskId');
  @override
  late final GeneratedColumn<String> taskId = GeneratedColumn<String>(
    'task_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tagIdMeta = const VerificationMeta('tagId');
  @override
  late final GeneratedColumn<String> tagId = GeneratedColumn<String>(
    'tag_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [taskId, tagId, deletedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'task_tags';
  @override
  VerificationContext validateIntegrity(
    Insertable<TaskTag> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('task_id')) {
      context.handle(
        _taskIdMeta,
        taskId.isAcceptableOrUnknown(data['task_id']!, _taskIdMeta),
      );
    } else if (isInserting) {
      context.missing(_taskIdMeta);
    }
    if (data.containsKey('tag_id')) {
      context.handle(
        _tagIdMeta,
        tagId.isAcceptableOrUnknown(data['tag_id']!, _tagIdMeta),
      );
    } else if (isInserting) {
      context.missing(_tagIdMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {taskId, tagId};
  @override
  TaskTag map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TaskTag(
      taskId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}task_id'],
      )!,
      tagId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tag_id'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
    );
  }

  @override
  $TaskTagsTable createAlias(String alias) {
    return $TaskTagsTable(attachedDatabase, alias);
  }
}

class TaskTag extends DataClass implements Insertable<TaskTag> {
  final String taskId;
  final String tagId;
  final int? deletedAt;
  const TaskTag({required this.taskId, required this.tagId, this.deletedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['task_id'] = Variable<String>(taskId);
    map['tag_id'] = Variable<String>(tagId);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    return map;
  }

  TaskTagsCompanion toCompanion(bool nullToAbsent) {
    return TaskTagsCompanion(
      taskId: Value(taskId),
      tagId: Value(tagId),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory TaskTag.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TaskTag(
      taskId: serializer.fromJson<String>(json['taskId']),
      tagId: serializer.fromJson<String>(json['tagId']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'taskId': serializer.toJson<String>(taskId),
      'tagId': serializer.toJson<String>(tagId),
      'deletedAt': serializer.toJson<int?>(deletedAt),
    };
  }

  TaskTag copyWith({
    String? taskId,
    String? tagId,
    Value<int?> deletedAt = const Value.absent(),
  }) => TaskTag(
    taskId: taskId ?? this.taskId,
    tagId: tagId ?? this.tagId,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  TaskTag copyWithCompanion(TaskTagsCompanion data) {
    return TaskTag(
      taskId: data.taskId.present ? data.taskId.value : this.taskId,
      tagId: data.tagId.present ? data.tagId.value : this.tagId,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TaskTag(')
          ..write('taskId: $taskId, ')
          ..write('tagId: $tagId, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(taskId, tagId, deletedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TaskTag &&
          other.taskId == this.taskId &&
          other.tagId == this.tagId &&
          other.deletedAt == this.deletedAt);
}

class TaskTagsCompanion extends UpdateCompanion<TaskTag> {
  final Value<String> taskId;
  final Value<String> tagId;
  final Value<int?> deletedAt;
  final Value<int> rowid;
  const TaskTagsCompanion({
    this.taskId = const Value.absent(),
    this.tagId = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TaskTagsCompanion.insert({
    required String taskId,
    required String tagId,
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : taskId = Value(taskId),
       tagId = Value(tagId);
  static Insertable<TaskTag> custom({
    Expression<String>? taskId,
    Expression<String>? tagId,
    Expression<int>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (taskId != null) 'task_id': taskId,
      if (tagId != null) 'tag_id': tagId,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TaskTagsCompanion copyWith({
    Value<String>? taskId,
    Value<String>? tagId,
    Value<int?>? deletedAt,
    Value<int>? rowid,
  }) {
    return TaskTagsCompanion(
      taskId: taskId ?? this.taskId,
      tagId: tagId ?? this.tagId,
      deletedAt: deletedAt ?? this.deletedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (taskId.present) {
      map['task_id'] = Variable<String>(taskId.value);
    }
    if (tagId.present) {
      map['tag_id'] = Variable<String>(tagId.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TaskTagsCompanion(')
          ..write('taskId: $taskId, ')
          ..write('tagId: $tagId, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SavedFiltersTable extends SavedFilters
    with TableInfo<$SavedFiltersTable, SavedFilter> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SavedFiltersTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _filterConfigJsonMeta = const VerificationMeta(
    'filterConfigJson',
  );
  @override
  late final GeneratedColumn<String> filterConfigJson = GeneratedColumn<String>(
    'filter_config_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<String> sortOrder = GeneratedColumn<String>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    filterConfigJson,
    sortOrder,
    deletedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'saved_filters';
  @override
  VerificationContext validateIntegrity(
    Insertable<SavedFilter> instance, {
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
    if (data.containsKey('filter_config_json')) {
      context.handle(
        _filterConfigJsonMeta,
        filterConfigJson.isAcceptableOrUnknown(
          data['filter_config_json']!,
          _filterConfigJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_filterConfigJsonMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    } else if (isInserting) {
      context.missing(_sortOrderMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SavedFilter map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SavedFilter(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      filterConfigJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}filter_config_json'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sort_order'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
    );
  }

  @override
  $SavedFiltersTable createAlias(String alias) {
    return $SavedFiltersTable(attachedDatabase, alias);
  }
}

class SavedFilter extends DataClass implements Insertable<SavedFilter> {
  final String id;
  final String name;
  final String filterConfigJson;
  final String sortOrder;
  final int? deletedAt;
  const SavedFilter({
    required this.id,
    required this.name,
    required this.filterConfigJson,
    required this.sortOrder,
    this.deletedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['filter_config_json'] = Variable<String>(filterConfigJson);
    map['sort_order'] = Variable<String>(sortOrder);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    return map;
  }

  SavedFiltersCompanion toCompanion(bool nullToAbsent) {
    return SavedFiltersCompanion(
      id: Value(id),
      name: Value(name),
      filterConfigJson: Value(filterConfigJson),
      sortOrder: Value(sortOrder),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory SavedFilter.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SavedFilter(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      filterConfigJson: serializer.fromJson<String>(json['filterConfigJson']),
      sortOrder: serializer.fromJson<String>(json['sortOrder']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'filterConfigJson': serializer.toJson<String>(filterConfigJson),
      'sortOrder': serializer.toJson<String>(sortOrder),
      'deletedAt': serializer.toJson<int?>(deletedAt),
    };
  }

  SavedFilter copyWith({
    String? id,
    String? name,
    String? filterConfigJson,
    String? sortOrder,
    Value<int?> deletedAt = const Value.absent(),
  }) => SavedFilter(
    id: id ?? this.id,
    name: name ?? this.name,
    filterConfigJson: filterConfigJson ?? this.filterConfigJson,
    sortOrder: sortOrder ?? this.sortOrder,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  SavedFilter copyWithCompanion(SavedFiltersCompanion data) {
    return SavedFilter(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      filterConfigJson: data.filterConfigJson.present
          ? data.filterConfigJson.value
          : this.filterConfigJson,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SavedFilter(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('filterConfigJson: $filterConfigJson, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, name, filterConfigJson, sortOrder, deletedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SavedFilter &&
          other.id == this.id &&
          other.name == this.name &&
          other.filterConfigJson == this.filterConfigJson &&
          other.sortOrder == this.sortOrder &&
          other.deletedAt == this.deletedAt);
}

class SavedFiltersCompanion extends UpdateCompanion<SavedFilter> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> filterConfigJson;
  final Value<String> sortOrder;
  final Value<int?> deletedAt;
  final Value<int> rowid;
  const SavedFiltersCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.filterConfigJson = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SavedFiltersCompanion.insert({
    required String id,
    required String name,
    required String filterConfigJson,
    required String sortOrder,
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       filterConfigJson = Value(filterConfigJson),
       sortOrder = Value(sortOrder);
  static Insertable<SavedFilter> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? filterConfigJson,
    Expression<String>? sortOrder,
    Expression<int>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (filterConfigJson != null) 'filter_config_json': filterConfigJson,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SavedFiltersCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? filterConfigJson,
    Value<String>? sortOrder,
    Value<int?>? deletedAt,
    Value<int>? rowid,
  }) {
    return SavedFiltersCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      filterConfigJson: filterConfigJson ?? this.filterConfigJson,
      sortOrder: sortOrder ?? this.sortOrder,
      deletedAt: deletedAt ?? this.deletedAt,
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
    if (filterConfigJson.present) {
      map['filter_config_json'] = Variable<String>(filterConfigJson.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<String>(sortOrder.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SavedFiltersCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('filterConfigJson: $filterConfigJson, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $HabitsTable extends Habits with TableInfo<$HabitsTable, Habit> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $HabitsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _iconMeta = const VerificationMeta('icon');
  @override
  late final GeneratedColumn<String> icon = GeneratedColumn<String>(
    'icon',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('check_circle'),
  );
  static const VerificationMeta _colorTokenMeta = const VerificationMeta(
    'colorToken',
  );
  @override
  late final GeneratedColumn<String> colorToken = GeneratedColumn<String>(
    'color_token',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('sage'),
  );
  static const VerificationMeta _areaIdMeta = const VerificationMeta('areaId');
  @override
  late final GeneratedColumn<String> areaId = GeneratedColumn<String>(
    'area_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _habitTypeMeta = const VerificationMeta(
    'habitType',
  );
  @override
  late final GeneratedColumn<String> habitType = GeneratedColumn<String>(
    'habit_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('binary'),
  );
  static const VerificationMeta _scheduleTypeMeta = const VerificationMeta(
    'scheduleType',
  );
  @override
  late final GeneratedColumn<String> scheduleType = GeneratedColumn<String>(
    'schedule_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('daily'),
  );
  static const VerificationMeta _targetPerWeekMeta = const VerificationMeta(
    'targetPerWeek',
  );
  @override
  late final GeneratedColumn<int> targetPerWeek = GeneratedColumn<int>(
    'target_per_week',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _weekdaysMaskMeta = const VerificationMeta(
    'weekdaysMask',
  );
  @override
  late final GeneratedColumn<int> weekdaysMask = GeneratedColumn<int>(
    'weekdays_mask',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _intervalDaysMeta = const VerificationMeta(
    'intervalDays',
  );
  @override
  late final GeneratedColumn<int> intervalDays = GeneratedColumn<int>(
    'interval_days',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _anchorDateMeta = const VerificationMeta(
    'anchorDate',
  );
  @override
  late final GeneratedColumn<String> anchorDate = GeneratedColumn<String>(
    'anchor_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _timeOfDayMeta = const VerificationMeta(
    'timeOfDay',
  );
  @override
  late final GeneratedColumn<String> timeOfDay = GeneratedColumn<String>(
    'time_of_day',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('anytime'),
  );
  static const VerificationMeta _targetValueMeta = const VerificationMeta(
    'targetValue',
  );
  @override
  late final GeneratedColumn<double> targetValue = GeneratedColumn<double>(
    'target_value',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _stepValueMeta = const VerificationMeta(
    'stepValue',
  );
  @override
  late final GeneratedColumn<double> stepValue = GeneratedColumn<double>(
    'step_value',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _unitMeta = const VerificationMeta('unit');
  @override
  late final GeneratedColumn<String> unit = GeneratedColumn<String>(
    'unit',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _reminderTimeMeta = const VerificationMeta(
    'reminderTime',
  );
  @override
  late final GeneratedColumn<String> reminderTime = GeneratedColumn<String>(
    'reminder_time',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _reminderWeekdaysMaskMeta =
      const VerificationMeta('reminderWeekdaysMask');
  @override
  late final GeneratedColumn<int> reminderWeekdaysMask = GeneratedColumn<int>(
    'reminder_weekdays_mask',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _reminderDateMeta = const VerificationMeta(
    'reminderDate',
  );
  @override
  late final GeneratedColumn<String> reminderDate = GeneratedColumn<String>(
    'reminder_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _courseStartDateMeta = const VerificationMeta(
    'courseStartDate',
  );
  @override
  late final GeneratedColumn<String> courseStartDate = GeneratedColumn<String>(
    'course_start_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _courseDurationDaysMeta =
      const VerificationMeta('courseDurationDays');
  @override
  late final GeneratedColumn<int> courseDurationDays = GeneratedColumn<int>(
    'course_duration_days',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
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
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<String> sortOrder = GeneratedColumn<String>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isArchivedMeta = const VerificationMeta(
    'isArchived',
  );
  @override
  late final GeneratedColumn<bool> isArchived = GeneratedColumn<bool>(
    'is_archived',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_archived" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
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
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    icon,
    colorToken,
    areaId,
    habitType,
    scheduleType,
    targetPerWeek,
    weekdaysMask,
    intervalDays,
    anchorDate,
    timeOfDay,
    targetValue,
    stepValue,
    unit,
    reminderTime,
    reminderWeekdaysMask,
    reminderDate,
    courseStartDate,
    courseDurationDays,
    description,
    sortOrder,
    isArchived,
    createdAt,
    updatedAt,
    deletedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'habits';
  @override
  VerificationContext validateIntegrity(
    Insertable<Habit> instance, {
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
    if (data.containsKey('icon')) {
      context.handle(
        _iconMeta,
        icon.isAcceptableOrUnknown(data['icon']!, _iconMeta),
      );
    }
    if (data.containsKey('color_token')) {
      context.handle(
        _colorTokenMeta,
        colorToken.isAcceptableOrUnknown(data['color_token']!, _colorTokenMeta),
      );
    }
    if (data.containsKey('area_id')) {
      context.handle(
        _areaIdMeta,
        areaId.isAcceptableOrUnknown(data['area_id']!, _areaIdMeta),
      );
    }
    if (data.containsKey('habit_type')) {
      context.handle(
        _habitTypeMeta,
        habitType.isAcceptableOrUnknown(data['habit_type']!, _habitTypeMeta),
      );
    }
    if (data.containsKey('schedule_type')) {
      context.handle(
        _scheduleTypeMeta,
        scheduleType.isAcceptableOrUnknown(
          data['schedule_type']!,
          _scheduleTypeMeta,
        ),
      );
    }
    if (data.containsKey('target_per_week')) {
      context.handle(
        _targetPerWeekMeta,
        targetPerWeek.isAcceptableOrUnknown(
          data['target_per_week']!,
          _targetPerWeekMeta,
        ),
      );
    }
    if (data.containsKey('weekdays_mask')) {
      context.handle(
        _weekdaysMaskMeta,
        weekdaysMask.isAcceptableOrUnknown(
          data['weekdays_mask']!,
          _weekdaysMaskMeta,
        ),
      );
    }
    if (data.containsKey('interval_days')) {
      context.handle(
        _intervalDaysMeta,
        intervalDays.isAcceptableOrUnknown(
          data['interval_days']!,
          _intervalDaysMeta,
        ),
      );
    }
    if (data.containsKey('anchor_date')) {
      context.handle(
        _anchorDateMeta,
        anchorDate.isAcceptableOrUnknown(data['anchor_date']!, _anchorDateMeta),
      );
    } else if (isInserting) {
      context.missing(_anchorDateMeta);
    }
    if (data.containsKey('time_of_day')) {
      context.handle(
        _timeOfDayMeta,
        timeOfDay.isAcceptableOrUnknown(data['time_of_day']!, _timeOfDayMeta),
      );
    }
    if (data.containsKey('target_value')) {
      context.handle(
        _targetValueMeta,
        targetValue.isAcceptableOrUnknown(
          data['target_value']!,
          _targetValueMeta,
        ),
      );
    }
    if (data.containsKey('step_value')) {
      context.handle(
        _stepValueMeta,
        stepValue.isAcceptableOrUnknown(data['step_value']!, _stepValueMeta),
      );
    }
    if (data.containsKey('unit')) {
      context.handle(
        _unitMeta,
        unit.isAcceptableOrUnknown(data['unit']!, _unitMeta),
      );
    }
    if (data.containsKey('reminder_time')) {
      context.handle(
        _reminderTimeMeta,
        reminderTime.isAcceptableOrUnknown(
          data['reminder_time']!,
          _reminderTimeMeta,
        ),
      );
    }
    if (data.containsKey('reminder_weekdays_mask')) {
      context.handle(
        _reminderWeekdaysMaskMeta,
        reminderWeekdaysMask.isAcceptableOrUnknown(
          data['reminder_weekdays_mask']!,
          _reminderWeekdaysMaskMeta,
        ),
      );
    }
    if (data.containsKey('reminder_date')) {
      context.handle(
        _reminderDateMeta,
        reminderDate.isAcceptableOrUnknown(
          data['reminder_date']!,
          _reminderDateMeta,
        ),
      );
    }
    if (data.containsKey('course_start_date')) {
      context.handle(
        _courseStartDateMeta,
        courseStartDate.isAcceptableOrUnknown(
          data['course_start_date']!,
          _courseStartDateMeta,
        ),
      );
    }
    if (data.containsKey('course_duration_days')) {
      context.handle(
        _courseDurationDaysMeta,
        courseDurationDays.isAcceptableOrUnknown(
          data['course_duration_days']!,
          _courseDurationDaysMeta,
        ),
      );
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
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    } else if (isInserting) {
      context.missing(_sortOrderMeta);
    }
    if (data.containsKey('is_archived')) {
      context.handle(
        _isArchivedMeta,
        isArchived.isAcceptableOrUnknown(data['is_archived']!, _isArchivedMeta),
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
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Habit map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Habit(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      icon: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon'],
      )!,
      colorToken: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}color_token'],
      )!,
      areaId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}area_id'],
      ),
      habitType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}habit_type'],
      )!,
      scheduleType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}schedule_type'],
      )!,
      targetPerWeek: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}target_per_week'],
      ),
      weekdaysMask: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}weekdays_mask'],
      ),
      intervalDays: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}interval_days'],
      ),
      anchorDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}anchor_date'],
      )!,
      timeOfDay: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}time_of_day'],
      )!,
      targetValue: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}target_value'],
      ),
      stepValue: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}step_value'],
      ),
      unit: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}unit'],
      ),
      reminderTime: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reminder_time'],
      ),
      reminderWeekdaysMask: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}reminder_weekdays_mask'],
      ),
      reminderDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reminder_date'],
      ),
      courseStartDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}course_start_date'],
      ),
      courseDurationDays: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}course_duration_days'],
      ),
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      ),
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sort_order'],
      )!,
      isArchived: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_archived'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
    );
  }

  @override
  $HabitsTable createAlias(String alias) {
    return $HabitsTable(attachedDatabase, alias);
  }
}

class Habit extends DataClass implements Insertable<Habit> {
  final String id;
  final String name;
  final String icon;
  final String colorToken;
  final String? areaId;
  final String habitType;
  final String scheduleType;
  final int? targetPerWeek;
  final int? weekdaysMask;
  final int? intervalDays;
  final String anchorDate;
  final String timeOfDay;
  final double? targetValue;
  final double? stepValue;
  final String? unit;
  final String? reminderTime;
  final int? reminderWeekdaysMask;
  final String? reminderDate;
  final String? courseStartDate;
  final int? courseDurationDays;
  final String? description;
  final String sortOrder;
  final bool isArchived;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;
  const Habit({
    required this.id,
    required this.name,
    required this.icon,
    required this.colorToken,
    this.areaId,
    required this.habitType,
    required this.scheduleType,
    this.targetPerWeek,
    this.weekdaysMask,
    this.intervalDays,
    required this.anchorDate,
    required this.timeOfDay,
    this.targetValue,
    this.stepValue,
    this.unit,
    this.reminderTime,
    this.reminderWeekdaysMask,
    this.reminderDate,
    this.courseStartDate,
    this.courseDurationDays,
    this.description,
    required this.sortOrder,
    required this.isArchived,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['icon'] = Variable<String>(icon);
    map['color_token'] = Variable<String>(colorToken);
    if (!nullToAbsent || areaId != null) {
      map['area_id'] = Variable<String>(areaId);
    }
    map['habit_type'] = Variable<String>(habitType);
    map['schedule_type'] = Variable<String>(scheduleType);
    if (!nullToAbsent || targetPerWeek != null) {
      map['target_per_week'] = Variable<int>(targetPerWeek);
    }
    if (!nullToAbsent || weekdaysMask != null) {
      map['weekdays_mask'] = Variable<int>(weekdaysMask);
    }
    if (!nullToAbsent || intervalDays != null) {
      map['interval_days'] = Variable<int>(intervalDays);
    }
    map['anchor_date'] = Variable<String>(anchorDate);
    map['time_of_day'] = Variable<String>(timeOfDay);
    if (!nullToAbsent || targetValue != null) {
      map['target_value'] = Variable<double>(targetValue);
    }
    if (!nullToAbsent || stepValue != null) {
      map['step_value'] = Variable<double>(stepValue);
    }
    if (!nullToAbsent || unit != null) {
      map['unit'] = Variable<String>(unit);
    }
    if (!nullToAbsent || reminderTime != null) {
      map['reminder_time'] = Variable<String>(reminderTime);
    }
    if (!nullToAbsent || reminderWeekdaysMask != null) {
      map['reminder_weekdays_mask'] = Variable<int>(reminderWeekdaysMask);
    }
    if (!nullToAbsent || reminderDate != null) {
      map['reminder_date'] = Variable<String>(reminderDate);
    }
    if (!nullToAbsent || courseStartDate != null) {
      map['course_start_date'] = Variable<String>(courseStartDate);
    }
    if (!nullToAbsent || courseDurationDays != null) {
      map['course_duration_days'] = Variable<int>(courseDurationDays);
    }
    if (!nullToAbsent || description != null) {
      map['description'] = Variable<String>(description);
    }
    map['sort_order'] = Variable<String>(sortOrder);
    map['is_archived'] = Variable<bool>(isArchived);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    return map;
  }

  HabitsCompanion toCompanion(bool nullToAbsent) {
    return HabitsCompanion(
      id: Value(id),
      name: Value(name),
      icon: Value(icon),
      colorToken: Value(colorToken),
      areaId: areaId == null && nullToAbsent
          ? const Value.absent()
          : Value(areaId),
      habitType: Value(habitType),
      scheduleType: Value(scheduleType),
      targetPerWeek: targetPerWeek == null && nullToAbsent
          ? const Value.absent()
          : Value(targetPerWeek),
      weekdaysMask: weekdaysMask == null && nullToAbsent
          ? const Value.absent()
          : Value(weekdaysMask),
      intervalDays: intervalDays == null && nullToAbsent
          ? const Value.absent()
          : Value(intervalDays),
      anchorDate: Value(anchorDate),
      timeOfDay: Value(timeOfDay),
      targetValue: targetValue == null && nullToAbsent
          ? const Value.absent()
          : Value(targetValue),
      stepValue: stepValue == null && nullToAbsent
          ? const Value.absent()
          : Value(stepValue),
      unit: unit == null && nullToAbsent ? const Value.absent() : Value(unit),
      reminderTime: reminderTime == null && nullToAbsent
          ? const Value.absent()
          : Value(reminderTime),
      reminderWeekdaysMask: reminderWeekdaysMask == null && nullToAbsent
          ? const Value.absent()
          : Value(reminderWeekdaysMask),
      reminderDate: reminderDate == null && nullToAbsent
          ? const Value.absent()
          : Value(reminderDate),
      courseStartDate: courseStartDate == null && nullToAbsent
          ? const Value.absent()
          : Value(courseStartDate),
      courseDurationDays: courseDurationDays == null && nullToAbsent
          ? const Value.absent()
          : Value(courseDurationDays),
      description: description == null && nullToAbsent
          ? const Value.absent()
          : Value(description),
      sortOrder: Value(sortOrder),
      isArchived: Value(isArchived),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory Habit.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Habit(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      icon: serializer.fromJson<String>(json['icon']),
      colorToken: serializer.fromJson<String>(json['colorToken']),
      areaId: serializer.fromJson<String?>(json['areaId']),
      habitType: serializer.fromJson<String>(json['habitType']),
      scheduleType: serializer.fromJson<String>(json['scheduleType']),
      targetPerWeek: serializer.fromJson<int?>(json['targetPerWeek']),
      weekdaysMask: serializer.fromJson<int?>(json['weekdaysMask']),
      intervalDays: serializer.fromJson<int?>(json['intervalDays']),
      anchorDate: serializer.fromJson<String>(json['anchorDate']),
      timeOfDay: serializer.fromJson<String>(json['timeOfDay']),
      targetValue: serializer.fromJson<double?>(json['targetValue']),
      stepValue: serializer.fromJson<double?>(json['stepValue']),
      unit: serializer.fromJson<String?>(json['unit']),
      reminderTime: serializer.fromJson<String?>(json['reminderTime']),
      reminderWeekdaysMask: serializer.fromJson<int?>(
        json['reminderWeekdaysMask'],
      ),
      reminderDate: serializer.fromJson<String?>(json['reminderDate']),
      courseStartDate: serializer.fromJson<String?>(json['courseStartDate']),
      courseDurationDays: serializer.fromJson<int?>(json['courseDurationDays']),
      description: serializer.fromJson<String?>(json['description']),
      sortOrder: serializer.fromJson<String>(json['sortOrder']),
      isArchived: serializer.fromJson<bool>(json['isArchived']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'icon': serializer.toJson<String>(icon),
      'colorToken': serializer.toJson<String>(colorToken),
      'areaId': serializer.toJson<String?>(areaId),
      'habitType': serializer.toJson<String>(habitType),
      'scheduleType': serializer.toJson<String>(scheduleType),
      'targetPerWeek': serializer.toJson<int?>(targetPerWeek),
      'weekdaysMask': serializer.toJson<int?>(weekdaysMask),
      'intervalDays': serializer.toJson<int?>(intervalDays),
      'anchorDate': serializer.toJson<String>(anchorDate),
      'timeOfDay': serializer.toJson<String>(timeOfDay),
      'targetValue': serializer.toJson<double?>(targetValue),
      'stepValue': serializer.toJson<double?>(stepValue),
      'unit': serializer.toJson<String?>(unit),
      'reminderTime': serializer.toJson<String?>(reminderTime),
      'reminderWeekdaysMask': serializer.toJson<int?>(reminderWeekdaysMask),
      'reminderDate': serializer.toJson<String?>(reminderDate),
      'courseStartDate': serializer.toJson<String?>(courseStartDate),
      'courseDurationDays': serializer.toJson<int?>(courseDurationDays),
      'description': serializer.toJson<String?>(description),
      'sortOrder': serializer.toJson<String>(sortOrder),
      'isArchived': serializer.toJson<bool>(isArchived),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
      'deletedAt': serializer.toJson<int?>(deletedAt),
    };
  }

  Habit copyWith({
    String? id,
    String? name,
    String? icon,
    String? colorToken,
    Value<String?> areaId = const Value.absent(),
    String? habitType,
    String? scheduleType,
    Value<int?> targetPerWeek = const Value.absent(),
    Value<int?> weekdaysMask = const Value.absent(),
    Value<int?> intervalDays = const Value.absent(),
    String? anchorDate,
    String? timeOfDay,
    Value<double?> targetValue = const Value.absent(),
    Value<double?> stepValue = const Value.absent(),
    Value<String?> unit = const Value.absent(),
    Value<String?> reminderTime = const Value.absent(),
    Value<int?> reminderWeekdaysMask = const Value.absent(),
    Value<String?> reminderDate = const Value.absent(),
    Value<String?> courseStartDate = const Value.absent(),
    Value<int?> courseDurationDays = const Value.absent(),
    Value<String?> description = const Value.absent(),
    String? sortOrder,
    bool? isArchived,
    int? createdAt,
    int? updatedAt,
    Value<int?> deletedAt = const Value.absent(),
  }) => Habit(
    id: id ?? this.id,
    name: name ?? this.name,
    icon: icon ?? this.icon,
    colorToken: colorToken ?? this.colorToken,
    areaId: areaId.present ? areaId.value : this.areaId,
    habitType: habitType ?? this.habitType,
    scheduleType: scheduleType ?? this.scheduleType,
    targetPerWeek: targetPerWeek.present
        ? targetPerWeek.value
        : this.targetPerWeek,
    weekdaysMask: weekdaysMask.present ? weekdaysMask.value : this.weekdaysMask,
    intervalDays: intervalDays.present ? intervalDays.value : this.intervalDays,
    anchorDate: anchorDate ?? this.anchorDate,
    timeOfDay: timeOfDay ?? this.timeOfDay,
    targetValue: targetValue.present ? targetValue.value : this.targetValue,
    stepValue: stepValue.present ? stepValue.value : this.stepValue,
    unit: unit.present ? unit.value : this.unit,
    reminderTime: reminderTime.present ? reminderTime.value : this.reminderTime,
    reminderWeekdaysMask: reminderWeekdaysMask.present
        ? reminderWeekdaysMask.value
        : this.reminderWeekdaysMask,
    reminderDate: reminderDate.present ? reminderDate.value : this.reminderDate,
    courseStartDate: courseStartDate.present
        ? courseStartDate.value
        : this.courseStartDate,
    courseDurationDays: courseDurationDays.present
        ? courseDurationDays.value
        : this.courseDurationDays,
    description: description.present ? description.value : this.description,
    sortOrder: sortOrder ?? this.sortOrder,
    isArchived: isArchived ?? this.isArchived,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  Habit copyWithCompanion(HabitsCompanion data) {
    return Habit(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      icon: data.icon.present ? data.icon.value : this.icon,
      colorToken: data.colorToken.present
          ? data.colorToken.value
          : this.colorToken,
      areaId: data.areaId.present ? data.areaId.value : this.areaId,
      habitType: data.habitType.present ? data.habitType.value : this.habitType,
      scheduleType: data.scheduleType.present
          ? data.scheduleType.value
          : this.scheduleType,
      targetPerWeek: data.targetPerWeek.present
          ? data.targetPerWeek.value
          : this.targetPerWeek,
      weekdaysMask: data.weekdaysMask.present
          ? data.weekdaysMask.value
          : this.weekdaysMask,
      intervalDays: data.intervalDays.present
          ? data.intervalDays.value
          : this.intervalDays,
      anchorDate: data.anchorDate.present
          ? data.anchorDate.value
          : this.anchorDate,
      timeOfDay: data.timeOfDay.present ? data.timeOfDay.value : this.timeOfDay,
      targetValue: data.targetValue.present
          ? data.targetValue.value
          : this.targetValue,
      stepValue: data.stepValue.present ? data.stepValue.value : this.stepValue,
      unit: data.unit.present ? data.unit.value : this.unit,
      reminderTime: data.reminderTime.present
          ? data.reminderTime.value
          : this.reminderTime,
      reminderWeekdaysMask: data.reminderWeekdaysMask.present
          ? data.reminderWeekdaysMask.value
          : this.reminderWeekdaysMask,
      reminderDate: data.reminderDate.present
          ? data.reminderDate.value
          : this.reminderDate,
      courseStartDate: data.courseStartDate.present
          ? data.courseStartDate.value
          : this.courseStartDate,
      courseDurationDays: data.courseDurationDays.present
          ? data.courseDurationDays.value
          : this.courseDurationDays,
      description: data.description.present
          ? data.description.value
          : this.description,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      isArchived: data.isArchived.present
          ? data.isArchived.value
          : this.isArchived,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Habit(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('icon: $icon, ')
          ..write('colorToken: $colorToken, ')
          ..write('areaId: $areaId, ')
          ..write('habitType: $habitType, ')
          ..write('scheduleType: $scheduleType, ')
          ..write('targetPerWeek: $targetPerWeek, ')
          ..write('weekdaysMask: $weekdaysMask, ')
          ..write('intervalDays: $intervalDays, ')
          ..write('anchorDate: $anchorDate, ')
          ..write('timeOfDay: $timeOfDay, ')
          ..write('targetValue: $targetValue, ')
          ..write('stepValue: $stepValue, ')
          ..write('unit: $unit, ')
          ..write('reminderTime: $reminderTime, ')
          ..write('reminderWeekdaysMask: $reminderWeekdaysMask, ')
          ..write('reminderDate: $reminderDate, ')
          ..write('courseStartDate: $courseStartDate, ')
          ..write('courseDurationDays: $courseDurationDays, ')
          ..write('description: $description, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('isArchived: $isArchived, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    name,
    icon,
    colorToken,
    areaId,
    habitType,
    scheduleType,
    targetPerWeek,
    weekdaysMask,
    intervalDays,
    anchorDate,
    timeOfDay,
    targetValue,
    stepValue,
    unit,
    reminderTime,
    reminderWeekdaysMask,
    reminderDate,
    courseStartDate,
    courseDurationDays,
    description,
    sortOrder,
    isArchived,
    createdAt,
    updatedAt,
    deletedAt,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Habit &&
          other.id == this.id &&
          other.name == this.name &&
          other.icon == this.icon &&
          other.colorToken == this.colorToken &&
          other.areaId == this.areaId &&
          other.habitType == this.habitType &&
          other.scheduleType == this.scheduleType &&
          other.targetPerWeek == this.targetPerWeek &&
          other.weekdaysMask == this.weekdaysMask &&
          other.intervalDays == this.intervalDays &&
          other.anchorDate == this.anchorDate &&
          other.timeOfDay == this.timeOfDay &&
          other.targetValue == this.targetValue &&
          other.stepValue == this.stepValue &&
          other.unit == this.unit &&
          other.reminderTime == this.reminderTime &&
          other.reminderWeekdaysMask == this.reminderWeekdaysMask &&
          other.reminderDate == this.reminderDate &&
          other.courseStartDate == this.courseStartDate &&
          other.courseDurationDays == this.courseDurationDays &&
          other.description == this.description &&
          other.sortOrder == this.sortOrder &&
          other.isArchived == this.isArchived &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt);
}

class HabitsCompanion extends UpdateCompanion<Habit> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> icon;
  final Value<String> colorToken;
  final Value<String?> areaId;
  final Value<String> habitType;
  final Value<String> scheduleType;
  final Value<int?> targetPerWeek;
  final Value<int?> weekdaysMask;
  final Value<int?> intervalDays;
  final Value<String> anchorDate;
  final Value<String> timeOfDay;
  final Value<double?> targetValue;
  final Value<double?> stepValue;
  final Value<String?> unit;
  final Value<String?> reminderTime;
  final Value<int?> reminderWeekdaysMask;
  final Value<String?> reminderDate;
  final Value<String?> courseStartDate;
  final Value<int?> courseDurationDays;
  final Value<String?> description;
  final Value<String> sortOrder;
  final Value<bool> isArchived;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int?> deletedAt;
  final Value<int> rowid;
  const HabitsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.icon = const Value.absent(),
    this.colorToken = const Value.absent(),
    this.areaId = const Value.absent(),
    this.habitType = const Value.absent(),
    this.scheduleType = const Value.absent(),
    this.targetPerWeek = const Value.absent(),
    this.weekdaysMask = const Value.absent(),
    this.intervalDays = const Value.absent(),
    this.anchorDate = const Value.absent(),
    this.timeOfDay = const Value.absent(),
    this.targetValue = const Value.absent(),
    this.stepValue = const Value.absent(),
    this.unit = const Value.absent(),
    this.reminderTime = const Value.absent(),
    this.reminderWeekdaysMask = const Value.absent(),
    this.reminderDate = const Value.absent(),
    this.courseStartDate = const Value.absent(),
    this.courseDurationDays = const Value.absent(),
    this.description = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.isArchived = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  HabitsCompanion.insert({
    required String id,
    required String name,
    this.icon = const Value.absent(),
    this.colorToken = const Value.absent(),
    this.areaId = const Value.absent(),
    this.habitType = const Value.absent(),
    this.scheduleType = const Value.absent(),
    this.targetPerWeek = const Value.absent(),
    this.weekdaysMask = const Value.absent(),
    this.intervalDays = const Value.absent(),
    required String anchorDate,
    this.timeOfDay = const Value.absent(),
    this.targetValue = const Value.absent(),
    this.stepValue = const Value.absent(),
    this.unit = const Value.absent(),
    this.reminderTime = const Value.absent(),
    this.reminderWeekdaysMask = const Value.absent(),
    this.reminderDate = const Value.absent(),
    this.courseStartDate = const Value.absent(),
    this.courseDurationDays = const Value.absent(),
    this.description = const Value.absent(),
    required String sortOrder,
    this.isArchived = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       anchorDate = Value(anchorDate),
       sortOrder = Value(sortOrder),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<Habit> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? icon,
    Expression<String>? colorToken,
    Expression<String>? areaId,
    Expression<String>? habitType,
    Expression<String>? scheduleType,
    Expression<int>? targetPerWeek,
    Expression<int>? weekdaysMask,
    Expression<int>? intervalDays,
    Expression<String>? anchorDate,
    Expression<String>? timeOfDay,
    Expression<double>? targetValue,
    Expression<double>? stepValue,
    Expression<String>? unit,
    Expression<String>? reminderTime,
    Expression<int>? reminderWeekdaysMask,
    Expression<String>? reminderDate,
    Expression<String>? courseStartDate,
    Expression<int>? courseDurationDays,
    Expression<String>? description,
    Expression<String>? sortOrder,
    Expression<bool>? isArchived,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (icon != null) 'icon': icon,
      if (colorToken != null) 'color_token': colorToken,
      if (areaId != null) 'area_id': areaId,
      if (habitType != null) 'habit_type': habitType,
      if (scheduleType != null) 'schedule_type': scheduleType,
      if (targetPerWeek != null) 'target_per_week': targetPerWeek,
      if (weekdaysMask != null) 'weekdays_mask': weekdaysMask,
      if (intervalDays != null) 'interval_days': intervalDays,
      if (anchorDate != null) 'anchor_date': anchorDate,
      if (timeOfDay != null) 'time_of_day': timeOfDay,
      if (targetValue != null) 'target_value': targetValue,
      if (stepValue != null) 'step_value': stepValue,
      if (unit != null) 'unit': unit,
      if (reminderTime != null) 'reminder_time': reminderTime,
      if (reminderWeekdaysMask != null)
        'reminder_weekdays_mask': reminderWeekdaysMask,
      if (reminderDate != null) 'reminder_date': reminderDate,
      if (courseStartDate != null) 'course_start_date': courseStartDate,
      if (courseDurationDays != null)
        'course_duration_days': courseDurationDays,
      if (description != null) 'description': description,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (isArchived != null) 'is_archived': isArchived,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  HabitsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? icon,
    Value<String>? colorToken,
    Value<String?>? areaId,
    Value<String>? habitType,
    Value<String>? scheduleType,
    Value<int?>? targetPerWeek,
    Value<int?>? weekdaysMask,
    Value<int?>? intervalDays,
    Value<String>? anchorDate,
    Value<String>? timeOfDay,
    Value<double?>? targetValue,
    Value<double?>? stepValue,
    Value<String?>? unit,
    Value<String?>? reminderTime,
    Value<int?>? reminderWeekdaysMask,
    Value<String?>? reminderDate,
    Value<String?>? courseStartDate,
    Value<int?>? courseDurationDays,
    Value<String?>? description,
    Value<String>? sortOrder,
    Value<bool>? isArchived,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int?>? deletedAt,
    Value<int>? rowid,
  }) {
    return HabitsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      icon: icon ?? this.icon,
      colorToken: colorToken ?? this.colorToken,
      areaId: areaId ?? this.areaId,
      habitType: habitType ?? this.habitType,
      scheduleType: scheduleType ?? this.scheduleType,
      targetPerWeek: targetPerWeek ?? this.targetPerWeek,
      weekdaysMask: weekdaysMask ?? this.weekdaysMask,
      intervalDays: intervalDays ?? this.intervalDays,
      anchorDate: anchorDate ?? this.anchorDate,
      timeOfDay: timeOfDay ?? this.timeOfDay,
      targetValue: targetValue ?? this.targetValue,
      stepValue: stepValue ?? this.stepValue,
      unit: unit ?? this.unit,
      reminderTime: reminderTime ?? this.reminderTime,
      reminderWeekdaysMask: reminderWeekdaysMask ?? this.reminderWeekdaysMask,
      reminderDate: reminderDate ?? this.reminderDate,
      courseStartDate: courseStartDate ?? this.courseStartDate,
      courseDurationDays: courseDurationDays ?? this.courseDurationDays,
      description: description ?? this.description,
      sortOrder: sortOrder ?? this.sortOrder,
      isArchived: isArchived ?? this.isArchived,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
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
    if (icon.present) {
      map['icon'] = Variable<String>(icon.value);
    }
    if (colorToken.present) {
      map['color_token'] = Variable<String>(colorToken.value);
    }
    if (areaId.present) {
      map['area_id'] = Variable<String>(areaId.value);
    }
    if (habitType.present) {
      map['habit_type'] = Variable<String>(habitType.value);
    }
    if (scheduleType.present) {
      map['schedule_type'] = Variable<String>(scheduleType.value);
    }
    if (targetPerWeek.present) {
      map['target_per_week'] = Variable<int>(targetPerWeek.value);
    }
    if (weekdaysMask.present) {
      map['weekdays_mask'] = Variable<int>(weekdaysMask.value);
    }
    if (intervalDays.present) {
      map['interval_days'] = Variable<int>(intervalDays.value);
    }
    if (anchorDate.present) {
      map['anchor_date'] = Variable<String>(anchorDate.value);
    }
    if (timeOfDay.present) {
      map['time_of_day'] = Variable<String>(timeOfDay.value);
    }
    if (targetValue.present) {
      map['target_value'] = Variable<double>(targetValue.value);
    }
    if (stepValue.present) {
      map['step_value'] = Variable<double>(stepValue.value);
    }
    if (unit.present) {
      map['unit'] = Variable<String>(unit.value);
    }
    if (reminderTime.present) {
      map['reminder_time'] = Variable<String>(reminderTime.value);
    }
    if (reminderWeekdaysMask.present) {
      map['reminder_weekdays_mask'] = Variable<int>(reminderWeekdaysMask.value);
    }
    if (reminderDate.present) {
      map['reminder_date'] = Variable<String>(reminderDate.value);
    }
    if (courseStartDate.present) {
      map['course_start_date'] = Variable<String>(courseStartDate.value);
    }
    if (courseDurationDays.present) {
      map['course_duration_days'] = Variable<int>(courseDurationDays.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<String>(sortOrder.value);
    }
    if (isArchived.present) {
      map['is_archived'] = Variable<bool>(isArchived.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('HabitsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('icon: $icon, ')
          ..write('colorToken: $colorToken, ')
          ..write('areaId: $areaId, ')
          ..write('habitType: $habitType, ')
          ..write('scheduleType: $scheduleType, ')
          ..write('targetPerWeek: $targetPerWeek, ')
          ..write('weekdaysMask: $weekdaysMask, ')
          ..write('intervalDays: $intervalDays, ')
          ..write('anchorDate: $anchorDate, ')
          ..write('timeOfDay: $timeOfDay, ')
          ..write('targetValue: $targetValue, ')
          ..write('stepValue: $stepValue, ')
          ..write('unit: $unit, ')
          ..write('reminderTime: $reminderTime, ')
          ..write('reminderWeekdaysMask: $reminderWeekdaysMask, ')
          ..write('reminderDate: $reminderDate, ')
          ..write('courseStartDate: $courseStartDate, ')
          ..write('courseDurationDays: $courseDurationDays, ')
          ..write('description: $description, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('isArchived: $isArchived, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $HabitLogsTable extends HabitLogs
    with TableInfo<$HabitLogsTable, HabitLog> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $HabitLogsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _habitIdMeta = const VerificationMeta(
    'habitId',
  );
  @override
  late final GeneratedColumn<String> habitId = GeneratedColumn<String>(
    'habit_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateKeyMeta = const VerificationMeta(
    'dateKey',
  );
  @override
  late final GeneratedColumn<String> dateKey = GeneratedColumn<String>(
    'date_key',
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
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<double> value = GeneratedColumn<double>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0.0),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    habitId,
    dateKey,
    status,
    value,
    updatedAt,
    deletedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'habit_logs';
  @override
  VerificationContext validateIntegrity(
    Insertable<HabitLog> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('habit_id')) {
      context.handle(
        _habitIdMeta,
        habitId.isAcceptableOrUnknown(data['habit_id']!, _habitIdMeta),
      );
    } else if (isInserting) {
      context.missing(_habitIdMeta);
    }
    if (data.containsKey('date_key')) {
      context.handle(
        _dateKeyMeta,
        dateKey.isAcceptableOrUnknown(data['date_key']!, _dateKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_dateKeyMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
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
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  HabitLog map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return HabitLog(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      habitId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}habit_id'],
      )!,
      dateKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date_key'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}value'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
    );
  }

  @override
  $HabitLogsTable createAlias(String alias) {
    return $HabitLogsTable(attachedDatabase, alias);
  }
}

class HabitLog extends DataClass implements Insertable<HabitLog> {
  final String id;
  final String habitId;
  final String dateKey;
  final String status;
  final double value;
  final int updatedAt;
  final int? deletedAt;
  const HabitLog({
    required this.id,
    required this.habitId,
    required this.dateKey,
    required this.status,
    required this.value,
    required this.updatedAt,
    this.deletedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['habit_id'] = Variable<String>(habitId);
    map['date_key'] = Variable<String>(dateKey);
    map['status'] = Variable<String>(status);
    map['value'] = Variable<double>(value);
    map['updated_at'] = Variable<int>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    return map;
  }

  HabitLogsCompanion toCompanion(bool nullToAbsent) {
    return HabitLogsCompanion(
      id: Value(id),
      habitId: Value(habitId),
      dateKey: Value(dateKey),
      status: Value(status),
      value: Value(value),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory HabitLog.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return HabitLog(
      id: serializer.fromJson<String>(json['id']),
      habitId: serializer.fromJson<String>(json['habitId']),
      dateKey: serializer.fromJson<String>(json['dateKey']),
      status: serializer.fromJson<String>(json['status']),
      value: serializer.fromJson<double>(json['value']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'habitId': serializer.toJson<String>(habitId),
      'dateKey': serializer.toJson<String>(dateKey),
      'status': serializer.toJson<String>(status),
      'value': serializer.toJson<double>(value),
      'updatedAt': serializer.toJson<int>(updatedAt),
      'deletedAt': serializer.toJson<int?>(deletedAt),
    };
  }

  HabitLog copyWith({
    String? id,
    String? habitId,
    String? dateKey,
    String? status,
    double? value,
    int? updatedAt,
    Value<int?> deletedAt = const Value.absent(),
  }) => HabitLog(
    id: id ?? this.id,
    habitId: habitId ?? this.habitId,
    dateKey: dateKey ?? this.dateKey,
    status: status ?? this.status,
    value: value ?? this.value,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  HabitLog copyWithCompanion(HabitLogsCompanion data) {
    return HabitLog(
      id: data.id.present ? data.id.value : this.id,
      habitId: data.habitId.present ? data.habitId.value : this.habitId,
      dateKey: data.dateKey.present ? data.dateKey.value : this.dateKey,
      status: data.status.present ? data.status.value : this.status,
      value: data.value.present ? data.value.value : this.value,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('HabitLog(')
          ..write('id: $id, ')
          ..write('habitId: $habitId, ')
          ..write('dateKey: $dateKey, ')
          ..write('status: $status, ')
          ..write('value: $value, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, habitId, dateKey, status, value, updatedAt, deletedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is HabitLog &&
          other.id == this.id &&
          other.habitId == this.habitId &&
          other.dateKey == this.dateKey &&
          other.status == this.status &&
          other.value == this.value &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt);
}

class HabitLogsCompanion extends UpdateCompanion<HabitLog> {
  final Value<String> id;
  final Value<String> habitId;
  final Value<String> dateKey;
  final Value<String> status;
  final Value<double> value;
  final Value<int> updatedAt;
  final Value<int?> deletedAt;
  final Value<int> rowid;
  const HabitLogsCompanion({
    this.id = const Value.absent(),
    this.habitId = const Value.absent(),
    this.dateKey = const Value.absent(),
    this.status = const Value.absent(),
    this.value = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  HabitLogsCompanion.insert({
    required String id,
    required String habitId,
    required String dateKey,
    required String status,
    this.value = const Value.absent(),
    required int updatedAt,
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       habitId = Value(habitId),
       dateKey = Value(dateKey),
       status = Value(status),
       updatedAt = Value(updatedAt);
  static Insertable<HabitLog> custom({
    Expression<String>? id,
    Expression<String>? habitId,
    Expression<String>? dateKey,
    Expression<String>? status,
    Expression<double>? value,
    Expression<int>? updatedAt,
    Expression<int>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (habitId != null) 'habit_id': habitId,
      if (dateKey != null) 'date_key': dateKey,
      if (status != null) 'status': status,
      if (value != null) 'value': value,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  HabitLogsCompanion copyWith({
    Value<String>? id,
    Value<String>? habitId,
    Value<String>? dateKey,
    Value<String>? status,
    Value<double>? value,
    Value<int>? updatedAt,
    Value<int?>? deletedAt,
    Value<int>? rowid,
  }) {
    return HabitLogsCompanion(
      id: id ?? this.id,
      habitId: habitId ?? this.habitId,
      dateKey: dateKey ?? this.dateKey,
      status: status ?? this.status,
      value: value ?? this.value,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (habitId.present) {
      map['habit_id'] = Variable<String>(habitId.value);
    }
    if (dateKey.present) {
      map['date_key'] = Variable<String>(dateKey.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (value.present) {
      map['value'] = Variable<double>(value.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('HabitLogsCompanion(')
          ..write('id: $id, ')
          ..write('habitId: $habitId, ')
          ..write('dateKey: $dateKey, ')
          ..write('status: $status, ')
          ..write('value: $value, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $GoalsTable extends Goals with TableInfo<$GoalsTable, Goal> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $GoalsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _descriptionMdMeta = const VerificationMeta(
    'descriptionMd',
  );
  @override
  late final GeneratedColumn<String> descriptionMd = GeneratedColumn<String>(
    'description_md',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _areaIdMeta = const VerificationMeta('areaId');
  @override
  late final GeneratedColumn<String> areaId = GeneratedColumn<String>(
    'area_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _horizonMeta = const VerificationMeta(
    'horizon',
  );
  @override
  late final GeneratedColumn<String> horizon = GeneratedColumn<String>(
    'horizon',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('quarter'),
  );
  static const VerificationMeta _periodKeyMeta = const VerificationMeta(
    'periodKey',
  );
  @override
  late final GeneratedColumn<String> periodKey = GeneratedColumn<String>(
    'period_key',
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
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _targetDateMeta = const VerificationMeta(
    'targetDate',
  );
  @override
  late final GeneratedColumn<String> targetDate = GeneratedColumn<String>(
    'target_date',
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
    requiredDuringInsert: false,
    defaultValue: const Constant('active'),
  );
  static const VerificationMeta _progressModeMeta = const VerificationMeta(
    'progressMode',
  );
  @override
  late final GeneratedColumn<String> progressMode = GeneratedColumn<String>(
    'progress_mode',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('auto'),
  );
  static const VerificationMeta _targetValueMeta = const VerificationMeta(
    'targetValue',
  );
  @override
  late final GeneratedColumn<double> targetValue = GeneratedColumn<double>(
    'target_value',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(100.0),
  );
  static const VerificationMeta _currentValueMeta = const VerificationMeta(
    'currentValue',
  );
  @override
  late final GeneratedColumn<double> currentValue = GeneratedColumn<double>(
    'current_value',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0.0),
  );
  static const VerificationMeta _unitMeta = const VerificationMeta('unit');
  @override
  late final GeneratedColumn<String> unit = GeneratedColumn<String>(
    'unit',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _colorTokenMeta = const VerificationMeta(
    'colorToken',
  );
  @override
  late final GeneratedColumn<String> colorToken = GeneratedColumn<String>(
    'color_token',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('indigo'),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<String> sortOrder = GeneratedColumn<String>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.string,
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
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    title,
    descriptionMd,
    areaId,
    horizon,
    periodKey,
    startDate,
    targetDate,
    status,
    progressMode,
    targetValue,
    currentValue,
    unit,
    colorToken,
    sortOrder,
    createdAt,
    updatedAt,
    deletedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'goals';
  @override
  VerificationContext validateIntegrity(
    Insertable<Goal> instance, {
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
    if (data.containsKey('description_md')) {
      context.handle(
        _descriptionMdMeta,
        descriptionMd.isAcceptableOrUnknown(
          data['description_md']!,
          _descriptionMdMeta,
        ),
      );
    }
    if (data.containsKey('area_id')) {
      context.handle(
        _areaIdMeta,
        areaId.isAcceptableOrUnknown(data['area_id']!, _areaIdMeta),
      );
    }
    if (data.containsKey('horizon')) {
      context.handle(
        _horizonMeta,
        horizon.isAcceptableOrUnknown(data['horizon']!, _horizonMeta),
      );
    }
    if (data.containsKey('period_key')) {
      context.handle(
        _periodKeyMeta,
        periodKey.isAcceptableOrUnknown(data['period_key']!, _periodKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_periodKeyMeta);
    }
    if (data.containsKey('start_date')) {
      context.handle(
        _startDateMeta,
        startDate.isAcceptableOrUnknown(data['start_date']!, _startDateMeta),
      );
    }
    if (data.containsKey('target_date')) {
      context.handle(
        _targetDateMeta,
        targetDate.isAcceptableOrUnknown(data['target_date']!, _targetDateMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('progress_mode')) {
      context.handle(
        _progressModeMeta,
        progressMode.isAcceptableOrUnknown(
          data['progress_mode']!,
          _progressModeMeta,
        ),
      );
    }
    if (data.containsKey('target_value')) {
      context.handle(
        _targetValueMeta,
        targetValue.isAcceptableOrUnknown(
          data['target_value']!,
          _targetValueMeta,
        ),
      );
    }
    if (data.containsKey('current_value')) {
      context.handle(
        _currentValueMeta,
        currentValue.isAcceptableOrUnknown(
          data['current_value']!,
          _currentValueMeta,
        ),
      );
    }
    if (data.containsKey('unit')) {
      context.handle(
        _unitMeta,
        unit.isAcceptableOrUnknown(data['unit']!, _unitMeta),
      );
    }
    if (data.containsKey('color_token')) {
      context.handle(
        _colorTokenMeta,
        colorToken.isAcceptableOrUnknown(data['color_token']!, _colorTokenMeta),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    } else if (isInserting) {
      context.missing(_sortOrderMeta);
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
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Goal map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Goal(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      descriptionMd: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description_md'],
      ),
      areaId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}area_id'],
      ),
      horizon: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}horizon'],
      )!,
      periodKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}period_key'],
      )!,
      startDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}start_date'],
      ),
      targetDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}target_date'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      progressMode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}progress_mode'],
      )!,
      targetValue: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}target_value'],
      )!,
      currentValue: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}current_value'],
      )!,
      unit: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}unit'],
      ),
      colorToken: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}color_token'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sort_order'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
    );
  }

  @override
  $GoalsTable createAlias(String alias) {
    return $GoalsTable(attachedDatabase, alias);
  }
}

class Goal extends DataClass implements Insertable<Goal> {
  final String id;
  final String title;
  final String? descriptionMd;
  final String? areaId;
  final String horizon;
  final String periodKey;
  final String? startDate;
  final String? targetDate;
  final String status;
  final String progressMode;
  final double targetValue;
  final double currentValue;
  final String? unit;
  final String colorToken;
  final String sortOrder;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;
  const Goal({
    required this.id,
    required this.title,
    this.descriptionMd,
    this.areaId,
    required this.horizon,
    required this.periodKey,
    this.startDate,
    this.targetDate,
    required this.status,
    required this.progressMode,
    required this.targetValue,
    required this.currentValue,
    this.unit,
    required this.colorToken,
    required this.sortOrder,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['title'] = Variable<String>(title);
    if (!nullToAbsent || descriptionMd != null) {
      map['description_md'] = Variable<String>(descriptionMd);
    }
    if (!nullToAbsent || areaId != null) {
      map['area_id'] = Variable<String>(areaId);
    }
    map['horizon'] = Variable<String>(horizon);
    map['period_key'] = Variable<String>(periodKey);
    if (!nullToAbsent || startDate != null) {
      map['start_date'] = Variable<String>(startDate);
    }
    if (!nullToAbsent || targetDate != null) {
      map['target_date'] = Variable<String>(targetDate);
    }
    map['status'] = Variable<String>(status);
    map['progress_mode'] = Variable<String>(progressMode);
    map['target_value'] = Variable<double>(targetValue);
    map['current_value'] = Variable<double>(currentValue);
    if (!nullToAbsent || unit != null) {
      map['unit'] = Variable<String>(unit);
    }
    map['color_token'] = Variable<String>(colorToken);
    map['sort_order'] = Variable<String>(sortOrder);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    return map;
  }

  GoalsCompanion toCompanion(bool nullToAbsent) {
    return GoalsCompanion(
      id: Value(id),
      title: Value(title),
      descriptionMd: descriptionMd == null && nullToAbsent
          ? const Value.absent()
          : Value(descriptionMd),
      areaId: areaId == null && nullToAbsent
          ? const Value.absent()
          : Value(areaId),
      horizon: Value(horizon),
      periodKey: Value(periodKey),
      startDate: startDate == null && nullToAbsent
          ? const Value.absent()
          : Value(startDate),
      targetDate: targetDate == null && nullToAbsent
          ? const Value.absent()
          : Value(targetDate),
      status: Value(status),
      progressMode: Value(progressMode),
      targetValue: Value(targetValue),
      currentValue: Value(currentValue),
      unit: unit == null && nullToAbsent ? const Value.absent() : Value(unit),
      colorToken: Value(colorToken),
      sortOrder: Value(sortOrder),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory Goal.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Goal(
      id: serializer.fromJson<String>(json['id']),
      title: serializer.fromJson<String>(json['title']),
      descriptionMd: serializer.fromJson<String?>(json['descriptionMd']),
      areaId: serializer.fromJson<String?>(json['areaId']),
      horizon: serializer.fromJson<String>(json['horizon']),
      periodKey: serializer.fromJson<String>(json['periodKey']),
      startDate: serializer.fromJson<String?>(json['startDate']),
      targetDate: serializer.fromJson<String?>(json['targetDate']),
      status: serializer.fromJson<String>(json['status']),
      progressMode: serializer.fromJson<String>(json['progressMode']),
      targetValue: serializer.fromJson<double>(json['targetValue']),
      currentValue: serializer.fromJson<double>(json['currentValue']),
      unit: serializer.fromJson<String?>(json['unit']),
      colorToken: serializer.fromJson<String>(json['colorToken']),
      sortOrder: serializer.fromJson<String>(json['sortOrder']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'title': serializer.toJson<String>(title),
      'descriptionMd': serializer.toJson<String?>(descriptionMd),
      'areaId': serializer.toJson<String?>(areaId),
      'horizon': serializer.toJson<String>(horizon),
      'periodKey': serializer.toJson<String>(periodKey),
      'startDate': serializer.toJson<String?>(startDate),
      'targetDate': serializer.toJson<String?>(targetDate),
      'status': serializer.toJson<String>(status),
      'progressMode': serializer.toJson<String>(progressMode),
      'targetValue': serializer.toJson<double>(targetValue),
      'currentValue': serializer.toJson<double>(currentValue),
      'unit': serializer.toJson<String?>(unit),
      'colorToken': serializer.toJson<String>(colorToken),
      'sortOrder': serializer.toJson<String>(sortOrder),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
      'deletedAt': serializer.toJson<int?>(deletedAt),
    };
  }

  Goal copyWith({
    String? id,
    String? title,
    Value<String?> descriptionMd = const Value.absent(),
    Value<String?> areaId = const Value.absent(),
    String? horizon,
    String? periodKey,
    Value<String?> startDate = const Value.absent(),
    Value<String?> targetDate = const Value.absent(),
    String? status,
    String? progressMode,
    double? targetValue,
    double? currentValue,
    Value<String?> unit = const Value.absent(),
    String? colorToken,
    String? sortOrder,
    int? createdAt,
    int? updatedAt,
    Value<int?> deletedAt = const Value.absent(),
  }) => Goal(
    id: id ?? this.id,
    title: title ?? this.title,
    descriptionMd: descriptionMd.present
        ? descriptionMd.value
        : this.descriptionMd,
    areaId: areaId.present ? areaId.value : this.areaId,
    horizon: horizon ?? this.horizon,
    periodKey: periodKey ?? this.periodKey,
    startDate: startDate.present ? startDate.value : this.startDate,
    targetDate: targetDate.present ? targetDate.value : this.targetDate,
    status: status ?? this.status,
    progressMode: progressMode ?? this.progressMode,
    targetValue: targetValue ?? this.targetValue,
    currentValue: currentValue ?? this.currentValue,
    unit: unit.present ? unit.value : this.unit,
    colorToken: colorToken ?? this.colorToken,
    sortOrder: sortOrder ?? this.sortOrder,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  Goal copyWithCompanion(GoalsCompanion data) {
    return Goal(
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      descriptionMd: data.descriptionMd.present
          ? data.descriptionMd.value
          : this.descriptionMd,
      areaId: data.areaId.present ? data.areaId.value : this.areaId,
      horizon: data.horizon.present ? data.horizon.value : this.horizon,
      periodKey: data.periodKey.present ? data.periodKey.value : this.periodKey,
      startDate: data.startDate.present ? data.startDate.value : this.startDate,
      targetDate: data.targetDate.present
          ? data.targetDate.value
          : this.targetDate,
      status: data.status.present ? data.status.value : this.status,
      progressMode: data.progressMode.present
          ? data.progressMode.value
          : this.progressMode,
      targetValue: data.targetValue.present
          ? data.targetValue.value
          : this.targetValue,
      currentValue: data.currentValue.present
          ? data.currentValue.value
          : this.currentValue,
      unit: data.unit.present ? data.unit.value : this.unit,
      colorToken: data.colorToken.present
          ? data.colorToken.value
          : this.colorToken,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Goal(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('descriptionMd: $descriptionMd, ')
          ..write('areaId: $areaId, ')
          ..write('horizon: $horizon, ')
          ..write('periodKey: $periodKey, ')
          ..write('startDate: $startDate, ')
          ..write('targetDate: $targetDate, ')
          ..write('status: $status, ')
          ..write('progressMode: $progressMode, ')
          ..write('targetValue: $targetValue, ')
          ..write('currentValue: $currentValue, ')
          ..write('unit: $unit, ')
          ..write('colorToken: $colorToken, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    title,
    descriptionMd,
    areaId,
    horizon,
    periodKey,
    startDate,
    targetDate,
    status,
    progressMode,
    targetValue,
    currentValue,
    unit,
    colorToken,
    sortOrder,
    createdAt,
    updatedAt,
    deletedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Goal &&
          other.id == this.id &&
          other.title == this.title &&
          other.descriptionMd == this.descriptionMd &&
          other.areaId == this.areaId &&
          other.horizon == this.horizon &&
          other.periodKey == this.periodKey &&
          other.startDate == this.startDate &&
          other.targetDate == this.targetDate &&
          other.status == this.status &&
          other.progressMode == this.progressMode &&
          other.targetValue == this.targetValue &&
          other.currentValue == this.currentValue &&
          other.unit == this.unit &&
          other.colorToken == this.colorToken &&
          other.sortOrder == this.sortOrder &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt);
}

class GoalsCompanion extends UpdateCompanion<Goal> {
  final Value<String> id;
  final Value<String> title;
  final Value<String?> descriptionMd;
  final Value<String?> areaId;
  final Value<String> horizon;
  final Value<String> periodKey;
  final Value<String?> startDate;
  final Value<String?> targetDate;
  final Value<String> status;
  final Value<String> progressMode;
  final Value<double> targetValue;
  final Value<double> currentValue;
  final Value<String?> unit;
  final Value<String> colorToken;
  final Value<String> sortOrder;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int?> deletedAt;
  final Value<int> rowid;
  const GoalsCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.descriptionMd = const Value.absent(),
    this.areaId = const Value.absent(),
    this.horizon = const Value.absent(),
    this.periodKey = const Value.absent(),
    this.startDate = const Value.absent(),
    this.targetDate = const Value.absent(),
    this.status = const Value.absent(),
    this.progressMode = const Value.absent(),
    this.targetValue = const Value.absent(),
    this.currentValue = const Value.absent(),
    this.unit = const Value.absent(),
    this.colorToken = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  GoalsCompanion.insert({
    required String id,
    required String title,
    this.descriptionMd = const Value.absent(),
    this.areaId = const Value.absent(),
    this.horizon = const Value.absent(),
    required String periodKey,
    this.startDate = const Value.absent(),
    this.targetDate = const Value.absent(),
    this.status = const Value.absent(),
    this.progressMode = const Value.absent(),
    this.targetValue = const Value.absent(),
    this.currentValue = const Value.absent(),
    this.unit = const Value.absent(),
    this.colorToken = const Value.absent(),
    required String sortOrder,
    required int createdAt,
    required int updatedAt,
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       title = Value(title),
       periodKey = Value(periodKey),
       sortOrder = Value(sortOrder),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<Goal> custom({
    Expression<String>? id,
    Expression<String>? title,
    Expression<String>? descriptionMd,
    Expression<String>? areaId,
    Expression<String>? horizon,
    Expression<String>? periodKey,
    Expression<String>? startDate,
    Expression<String>? targetDate,
    Expression<String>? status,
    Expression<String>? progressMode,
    Expression<double>? targetValue,
    Expression<double>? currentValue,
    Expression<String>? unit,
    Expression<String>? colorToken,
    Expression<String>? sortOrder,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (descriptionMd != null) 'description_md': descriptionMd,
      if (areaId != null) 'area_id': areaId,
      if (horizon != null) 'horizon': horizon,
      if (periodKey != null) 'period_key': periodKey,
      if (startDate != null) 'start_date': startDate,
      if (targetDate != null) 'target_date': targetDate,
      if (status != null) 'status': status,
      if (progressMode != null) 'progress_mode': progressMode,
      if (targetValue != null) 'target_value': targetValue,
      if (currentValue != null) 'current_value': currentValue,
      if (unit != null) 'unit': unit,
      if (colorToken != null) 'color_token': colorToken,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  GoalsCompanion copyWith({
    Value<String>? id,
    Value<String>? title,
    Value<String?>? descriptionMd,
    Value<String?>? areaId,
    Value<String>? horizon,
    Value<String>? periodKey,
    Value<String?>? startDate,
    Value<String?>? targetDate,
    Value<String>? status,
    Value<String>? progressMode,
    Value<double>? targetValue,
    Value<double>? currentValue,
    Value<String?>? unit,
    Value<String>? colorToken,
    Value<String>? sortOrder,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int?>? deletedAt,
    Value<int>? rowid,
  }) {
    return GoalsCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      descriptionMd: descriptionMd ?? this.descriptionMd,
      areaId: areaId ?? this.areaId,
      horizon: horizon ?? this.horizon,
      periodKey: periodKey ?? this.periodKey,
      startDate: startDate ?? this.startDate,
      targetDate: targetDate ?? this.targetDate,
      status: status ?? this.status,
      progressMode: progressMode ?? this.progressMode,
      targetValue: targetValue ?? this.targetValue,
      currentValue: currentValue ?? this.currentValue,
      unit: unit ?? this.unit,
      colorToken: colorToken ?? this.colorToken,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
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
    if (descriptionMd.present) {
      map['description_md'] = Variable<String>(descriptionMd.value);
    }
    if (areaId.present) {
      map['area_id'] = Variable<String>(areaId.value);
    }
    if (horizon.present) {
      map['horizon'] = Variable<String>(horizon.value);
    }
    if (periodKey.present) {
      map['period_key'] = Variable<String>(periodKey.value);
    }
    if (startDate.present) {
      map['start_date'] = Variable<String>(startDate.value);
    }
    if (targetDate.present) {
      map['target_date'] = Variable<String>(targetDate.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (progressMode.present) {
      map['progress_mode'] = Variable<String>(progressMode.value);
    }
    if (targetValue.present) {
      map['target_value'] = Variable<double>(targetValue.value);
    }
    if (currentValue.present) {
      map['current_value'] = Variable<double>(currentValue.value);
    }
    if (unit.present) {
      map['unit'] = Variable<String>(unit.value);
    }
    if (colorToken.present) {
      map['color_token'] = Variable<String>(colorToken.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<String>(sortOrder.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('GoalsCompanion(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('descriptionMd: $descriptionMd, ')
          ..write('areaId: $areaId, ')
          ..write('horizon: $horizon, ')
          ..write('periodKey: $periodKey, ')
          ..write('startDate: $startDate, ')
          ..write('targetDate: $targetDate, ')
          ..write('status: $status, ')
          ..write('progressMode: $progressMode, ')
          ..write('targetValue: $targetValue, ')
          ..write('currentValue: $currentValue, ')
          ..write('unit: $unit, ')
          ..write('colorToken: $colorToken, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ReviewsTable extends Reviews with TableInfo<$ReviewsTable, Review> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReviewsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _reviewTypeMeta = const VerificationMeta(
    'reviewType',
  );
  @override
  late final GeneratedColumn<String> reviewType = GeneratedColumn<String>(
    'review_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _periodKeyMeta = const VerificationMeta(
    'periodKey',
  );
  @override
  late final GeneratedColumn<String> periodKey = GeneratedColumn<String>(
    'period_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _periodStartMeta = const VerificationMeta(
    'periodStart',
  );
  @override
  late final GeneratedColumn<String> periodStart = GeneratedColumn<String>(
    'period_start',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _periodEndMeta = const VerificationMeta(
    'periodEnd',
  );
  @override
  late final GeneratedColumn<String> periodEnd = GeneratedColumn<String>(
    'period_end',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _winsMdMeta = const VerificationMeta('winsMd');
  @override
  late final GeneratedColumn<String> winsMd = GeneratedColumn<String>(
    'wins_md',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _challengesMdMeta = const VerificationMeta(
    'challengesMd',
  );
  @override
  late final GeneratedColumn<String> challengesMd = GeneratedColumn<String>(
    'challenges_md',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _lessonsMdMeta = const VerificationMeta(
    'lessonsMd',
  );
  @override
  late final GeneratedColumn<String> lessonsMd = GeneratedColumn<String>(
    'lessons_md',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _nextFocusMdMeta = const VerificationMeta(
    'nextFocusMd',
  );
  @override
  late final GeneratedColumn<String> nextFocusMd = GeneratedColumn<String>(
    'next_focus_md',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _ratingMeta = const VerificationMeta('rating');
  @override
  late final GeneratedColumn<int> rating = GeneratedColumn<int>(
    'rating',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('draft'),
  );
  static const VerificationMeta _completedAtMeta = const VerificationMeta(
    'completedAt',
  );
  @override
  late final GeneratedColumn<int> completedAt = GeneratedColumn<int>(
    'completed_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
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
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    reviewType,
    periodKey,
    periodStart,
    periodEnd,
    winsMd,
    challengesMd,
    lessonsMd,
    nextFocusMd,
    rating,
    status,
    completedAt,
    createdAt,
    updatedAt,
    deletedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'reviews';
  @override
  VerificationContext validateIntegrity(
    Insertable<Review> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('review_type')) {
      context.handle(
        _reviewTypeMeta,
        reviewType.isAcceptableOrUnknown(data['review_type']!, _reviewTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_reviewTypeMeta);
    }
    if (data.containsKey('period_key')) {
      context.handle(
        _periodKeyMeta,
        periodKey.isAcceptableOrUnknown(data['period_key']!, _periodKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_periodKeyMeta);
    }
    if (data.containsKey('period_start')) {
      context.handle(
        _periodStartMeta,
        periodStart.isAcceptableOrUnknown(
          data['period_start']!,
          _periodStartMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_periodStartMeta);
    }
    if (data.containsKey('period_end')) {
      context.handle(
        _periodEndMeta,
        periodEnd.isAcceptableOrUnknown(data['period_end']!, _periodEndMeta),
      );
    } else if (isInserting) {
      context.missing(_periodEndMeta);
    }
    if (data.containsKey('wins_md')) {
      context.handle(
        _winsMdMeta,
        winsMd.isAcceptableOrUnknown(data['wins_md']!, _winsMdMeta),
      );
    }
    if (data.containsKey('challenges_md')) {
      context.handle(
        _challengesMdMeta,
        challengesMd.isAcceptableOrUnknown(
          data['challenges_md']!,
          _challengesMdMeta,
        ),
      );
    }
    if (data.containsKey('lessons_md')) {
      context.handle(
        _lessonsMdMeta,
        lessonsMd.isAcceptableOrUnknown(data['lessons_md']!, _lessonsMdMeta),
      );
    }
    if (data.containsKey('next_focus_md')) {
      context.handle(
        _nextFocusMdMeta,
        nextFocusMd.isAcceptableOrUnknown(
          data['next_focus_md']!,
          _nextFocusMdMeta,
        ),
      );
    }
    if (data.containsKey('rating')) {
      context.handle(
        _ratingMeta,
        rating.isAcceptableOrUnknown(data['rating']!, _ratingMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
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
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Review map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Review(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      reviewType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}review_type'],
      )!,
      periodKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}period_key'],
      )!,
      periodStart: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}period_start'],
      )!,
      periodEnd: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}period_end'],
      )!,
      winsMd: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}wins_md'],
      )!,
      challengesMd: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}challenges_md'],
      )!,
      lessonsMd: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}lessons_md'],
      )!,
      nextFocusMd: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}next_focus_md'],
      )!,
      rating: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rating'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      completedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}completed_at'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
    );
  }

  @override
  $ReviewsTable createAlias(String alias) {
    return $ReviewsTable(attachedDatabase, alias);
  }
}

class Review extends DataClass implements Insertable<Review> {
  final String id;
  final String reviewType;
  final String periodKey;
  final String periodStart;
  final String periodEnd;
  final String winsMd;
  final String challengesMd;
  final String lessonsMd;
  final String nextFocusMd;
  final int? rating;
  final String status;
  final int? completedAt;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;
  const Review({
    required this.id,
    required this.reviewType,
    required this.periodKey,
    required this.periodStart,
    required this.periodEnd,
    required this.winsMd,
    required this.challengesMd,
    required this.lessonsMd,
    required this.nextFocusMd,
    this.rating,
    required this.status,
    this.completedAt,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['review_type'] = Variable<String>(reviewType);
    map['period_key'] = Variable<String>(periodKey);
    map['period_start'] = Variable<String>(periodStart);
    map['period_end'] = Variable<String>(periodEnd);
    map['wins_md'] = Variable<String>(winsMd);
    map['challenges_md'] = Variable<String>(challengesMd);
    map['lessons_md'] = Variable<String>(lessonsMd);
    map['next_focus_md'] = Variable<String>(nextFocusMd);
    if (!nullToAbsent || rating != null) {
      map['rating'] = Variable<int>(rating);
    }
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || completedAt != null) {
      map['completed_at'] = Variable<int>(completedAt);
    }
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    return map;
  }

  ReviewsCompanion toCompanion(bool nullToAbsent) {
    return ReviewsCompanion(
      id: Value(id),
      reviewType: Value(reviewType),
      periodKey: Value(periodKey),
      periodStart: Value(periodStart),
      periodEnd: Value(periodEnd),
      winsMd: Value(winsMd),
      challengesMd: Value(challengesMd),
      lessonsMd: Value(lessonsMd),
      nextFocusMd: Value(nextFocusMd),
      rating: rating == null && nullToAbsent
          ? const Value.absent()
          : Value(rating),
      status: Value(status),
      completedAt: completedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(completedAt),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory Review.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Review(
      id: serializer.fromJson<String>(json['id']),
      reviewType: serializer.fromJson<String>(json['reviewType']),
      periodKey: serializer.fromJson<String>(json['periodKey']),
      periodStart: serializer.fromJson<String>(json['periodStart']),
      periodEnd: serializer.fromJson<String>(json['periodEnd']),
      winsMd: serializer.fromJson<String>(json['winsMd']),
      challengesMd: serializer.fromJson<String>(json['challengesMd']),
      lessonsMd: serializer.fromJson<String>(json['lessonsMd']),
      nextFocusMd: serializer.fromJson<String>(json['nextFocusMd']),
      rating: serializer.fromJson<int?>(json['rating']),
      status: serializer.fromJson<String>(json['status']),
      completedAt: serializer.fromJson<int?>(json['completedAt']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'reviewType': serializer.toJson<String>(reviewType),
      'periodKey': serializer.toJson<String>(periodKey),
      'periodStart': serializer.toJson<String>(periodStart),
      'periodEnd': serializer.toJson<String>(periodEnd),
      'winsMd': serializer.toJson<String>(winsMd),
      'challengesMd': serializer.toJson<String>(challengesMd),
      'lessonsMd': serializer.toJson<String>(lessonsMd),
      'nextFocusMd': serializer.toJson<String>(nextFocusMd),
      'rating': serializer.toJson<int?>(rating),
      'status': serializer.toJson<String>(status),
      'completedAt': serializer.toJson<int?>(completedAt),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
      'deletedAt': serializer.toJson<int?>(deletedAt),
    };
  }

  Review copyWith({
    String? id,
    String? reviewType,
    String? periodKey,
    String? periodStart,
    String? periodEnd,
    String? winsMd,
    String? challengesMd,
    String? lessonsMd,
    String? nextFocusMd,
    Value<int?> rating = const Value.absent(),
    String? status,
    Value<int?> completedAt = const Value.absent(),
    int? createdAt,
    int? updatedAt,
    Value<int?> deletedAt = const Value.absent(),
  }) => Review(
    id: id ?? this.id,
    reviewType: reviewType ?? this.reviewType,
    periodKey: periodKey ?? this.periodKey,
    periodStart: periodStart ?? this.periodStart,
    periodEnd: periodEnd ?? this.periodEnd,
    winsMd: winsMd ?? this.winsMd,
    challengesMd: challengesMd ?? this.challengesMd,
    lessonsMd: lessonsMd ?? this.lessonsMd,
    nextFocusMd: nextFocusMd ?? this.nextFocusMd,
    rating: rating.present ? rating.value : this.rating,
    status: status ?? this.status,
    completedAt: completedAt.present ? completedAt.value : this.completedAt,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  Review copyWithCompanion(ReviewsCompanion data) {
    return Review(
      id: data.id.present ? data.id.value : this.id,
      reviewType: data.reviewType.present
          ? data.reviewType.value
          : this.reviewType,
      periodKey: data.periodKey.present ? data.periodKey.value : this.periodKey,
      periodStart: data.periodStart.present
          ? data.periodStart.value
          : this.periodStart,
      periodEnd: data.periodEnd.present ? data.periodEnd.value : this.periodEnd,
      winsMd: data.winsMd.present ? data.winsMd.value : this.winsMd,
      challengesMd: data.challengesMd.present
          ? data.challengesMd.value
          : this.challengesMd,
      lessonsMd: data.lessonsMd.present ? data.lessonsMd.value : this.lessonsMd,
      nextFocusMd: data.nextFocusMd.present
          ? data.nextFocusMd.value
          : this.nextFocusMd,
      rating: data.rating.present ? data.rating.value : this.rating,
      status: data.status.present ? data.status.value : this.status,
      completedAt: data.completedAt.present
          ? data.completedAt.value
          : this.completedAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Review(')
          ..write('id: $id, ')
          ..write('reviewType: $reviewType, ')
          ..write('periodKey: $periodKey, ')
          ..write('periodStart: $periodStart, ')
          ..write('periodEnd: $periodEnd, ')
          ..write('winsMd: $winsMd, ')
          ..write('challengesMd: $challengesMd, ')
          ..write('lessonsMd: $lessonsMd, ')
          ..write('nextFocusMd: $nextFocusMd, ')
          ..write('rating: $rating, ')
          ..write('status: $status, ')
          ..write('completedAt: $completedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    reviewType,
    periodKey,
    periodStart,
    periodEnd,
    winsMd,
    challengesMd,
    lessonsMd,
    nextFocusMd,
    rating,
    status,
    completedAt,
    createdAt,
    updatedAt,
    deletedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Review &&
          other.id == this.id &&
          other.reviewType == this.reviewType &&
          other.periodKey == this.periodKey &&
          other.periodStart == this.periodStart &&
          other.periodEnd == this.periodEnd &&
          other.winsMd == this.winsMd &&
          other.challengesMd == this.challengesMd &&
          other.lessonsMd == this.lessonsMd &&
          other.nextFocusMd == this.nextFocusMd &&
          other.rating == this.rating &&
          other.status == this.status &&
          other.completedAt == this.completedAt &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt);
}

class ReviewsCompanion extends UpdateCompanion<Review> {
  final Value<String> id;
  final Value<String> reviewType;
  final Value<String> periodKey;
  final Value<String> periodStart;
  final Value<String> periodEnd;
  final Value<String> winsMd;
  final Value<String> challengesMd;
  final Value<String> lessonsMd;
  final Value<String> nextFocusMd;
  final Value<int?> rating;
  final Value<String> status;
  final Value<int?> completedAt;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int?> deletedAt;
  final Value<int> rowid;
  const ReviewsCompanion({
    this.id = const Value.absent(),
    this.reviewType = const Value.absent(),
    this.periodKey = const Value.absent(),
    this.periodStart = const Value.absent(),
    this.periodEnd = const Value.absent(),
    this.winsMd = const Value.absent(),
    this.challengesMd = const Value.absent(),
    this.lessonsMd = const Value.absent(),
    this.nextFocusMd = const Value.absent(),
    this.rating = const Value.absent(),
    this.status = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ReviewsCompanion.insert({
    required String id,
    required String reviewType,
    required String periodKey,
    required String periodStart,
    required String periodEnd,
    this.winsMd = const Value.absent(),
    this.challengesMd = const Value.absent(),
    this.lessonsMd = const Value.absent(),
    this.nextFocusMd = const Value.absent(),
    this.rating = const Value.absent(),
    this.status = const Value.absent(),
    this.completedAt = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       reviewType = Value(reviewType),
       periodKey = Value(periodKey),
       periodStart = Value(periodStart),
       periodEnd = Value(periodEnd),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<Review> custom({
    Expression<String>? id,
    Expression<String>? reviewType,
    Expression<String>? periodKey,
    Expression<String>? periodStart,
    Expression<String>? periodEnd,
    Expression<String>? winsMd,
    Expression<String>? challengesMd,
    Expression<String>? lessonsMd,
    Expression<String>? nextFocusMd,
    Expression<int>? rating,
    Expression<String>? status,
    Expression<int>? completedAt,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (reviewType != null) 'review_type': reviewType,
      if (periodKey != null) 'period_key': periodKey,
      if (periodStart != null) 'period_start': periodStart,
      if (periodEnd != null) 'period_end': periodEnd,
      if (winsMd != null) 'wins_md': winsMd,
      if (challengesMd != null) 'challenges_md': challengesMd,
      if (lessonsMd != null) 'lessons_md': lessonsMd,
      if (nextFocusMd != null) 'next_focus_md': nextFocusMd,
      if (rating != null) 'rating': rating,
      if (status != null) 'status': status,
      if (completedAt != null) 'completed_at': completedAt,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ReviewsCompanion copyWith({
    Value<String>? id,
    Value<String>? reviewType,
    Value<String>? periodKey,
    Value<String>? periodStart,
    Value<String>? periodEnd,
    Value<String>? winsMd,
    Value<String>? challengesMd,
    Value<String>? lessonsMd,
    Value<String>? nextFocusMd,
    Value<int?>? rating,
    Value<String>? status,
    Value<int?>? completedAt,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int?>? deletedAt,
    Value<int>? rowid,
  }) {
    return ReviewsCompanion(
      id: id ?? this.id,
      reviewType: reviewType ?? this.reviewType,
      periodKey: periodKey ?? this.periodKey,
      periodStart: periodStart ?? this.periodStart,
      periodEnd: periodEnd ?? this.periodEnd,
      winsMd: winsMd ?? this.winsMd,
      challengesMd: challengesMd ?? this.challengesMd,
      lessonsMd: lessonsMd ?? this.lessonsMd,
      nextFocusMd: nextFocusMd ?? this.nextFocusMd,
      rating: rating ?? this.rating,
      status: status ?? this.status,
      completedAt: completedAt ?? this.completedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (reviewType.present) {
      map['review_type'] = Variable<String>(reviewType.value);
    }
    if (periodKey.present) {
      map['period_key'] = Variable<String>(periodKey.value);
    }
    if (periodStart.present) {
      map['period_start'] = Variable<String>(periodStart.value);
    }
    if (periodEnd.present) {
      map['period_end'] = Variable<String>(periodEnd.value);
    }
    if (winsMd.present) {
      map['wins_md'] = Variable<String>(winsMd.value);
    }
    if (challengesMd.present) {
      map['challenges_md'] = Variable<String>(challengesMd.value);
    }
    if (lessonsMd.present) {
      map['lessons_md'] = Variable<String>(lessonsMd.value);
    }
    if (nextFocusMd.present) {
      map['next_focus_md'] = Variable<String>(nextFocusMd.value);
    }
    if (rating.present) {
      map['rating'] = Variable<int>(rating.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (completedAt.present) {
      map['completed_at'] = Variable<int>(completedAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReviewsCompanion(')
          ..write('id: $id, ')
          ..write('reviewType: $reviewType, ')
          ..write('periodKey: $periodKey, ')
          ..write('periodStart: $periodStart, ')
          ..write('periodEnd: $periodEnd, ')
          ..write('winsMd: $winsMd, ')
          ..write('challengesMd: $challengesMd, ')
          ..write('lessonsMd: $lessonsMd, ')
          ..write('nextFocusMd: $nextFocusMd, ')
          ..write('rating: $rating, ')
          ..write('status: $status, ')
          ..write('completedAt: $completedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $HealthDailyLogsTable extends HealthDailyLogs
    with TableInfo<$HealthDailyLogsTable, HealthDailyLog> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $HealthDailyLogsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _dateKeyMeta = const VerificationMeta(
    'dateKey',
  );
  @override
  late final GeneratedColumn<String> dateKey = GeneratedColumn<String>(
    'date_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sleepHoursMeta = const VerificationMeta(
    'sleepHours',
  );
  @override
  late final GeneratedColumn<double> sleepHours = GeneratedColumn<double>(
    'sleep_hours',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sleepQualityMeta = const VerificationMeta(
    'sleepQuality',
  );
  @override
  late final GeneratedColumn<int> sleepQuality = GeneratedColumn<int>(
    'sleep_quality',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _moodMeta = const VerificationMeta('mood');
  @override
  late final GeneratedColumn<int> mood = GeneratedColumn<int>(
    'mood',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _energyMeta = const VerificationMeta('energy');
  @override
  late final GeneratedColumn<int> energy = GeneratedColumn<int>(
    'energy',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _weightKgMeta = const VerificationMeta(
    'weightKg',
  );
  @override
  late final GeneratedColumn<double> weightKg = GeneratedColumn<double>(
    'weight_kg',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _workoutFlagMeta = const VerificationMeta(
    'workoutFlag',
  );
  @override
  late final GeneratedColumn<bool> workoutFlag = GeneratedColumn<bool>(
    'workout_flag',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("workout_flag" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _workoutTypeMeta = const VerificationMeta(
    'workoutType',
  );
  @override
  late final GeneratedColumn<String> workoutType = GeneratedColumn<String>(
    'workout_type',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _notesMdMeta = const VerificationMeta(
    'notesMd',
  );
  @override
  late final GeneratedColumn<String> notesMd = GeneratedColumn<String>(
    'notes_md',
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
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    dateKey,
    sleepHours,
    sleepQuality,
    mood,
    energy,
    weightKg,
    workoutFlag,
    workoutType,
    notesMd,
    createdAt,
    updatedAt,
    deletedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'health_daily_logs';
  @override
  VerificationContext validateIntegrity(
    Insertable<HealthDailyLog> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('date_key')) {
      context.handle(
        _dateKeyMeta,
        dateKey.isAcceptableOrUnknown(data['date_key']!, _dateKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_dateKeyMeta);
    }
    if (data.containsKey('sleep_hours')) {
      context.handle(
        _sleepHoursMeta,
        sleepHours.isAcceptableOrUnknown(data['sleep_hours']!, _sleepHoursMeta),
      );
    }
    if (data.containsKey('sleep_quality')) {
      context.handle(
        _sleepQualityMeta,
        sleepQuality.isAcceptableOrUnknown(
          data['sleep_quality']!,
          _sleepQualityMeta,
        ),
      );
    }
    if (data.containsKey('mood')) {
      context.handle(
        _moodMeta,
        mood.isAcceptableOrUnknown(data['mood']!, _moodMeta),
      );
    }
    if (data.containsKey('energy')) {
      context.handle(
        _energyMeta,
        energy.isAcceptableOrUnknown(data['energy']!, _energyMeta),
      );
    }
    if (data.containsKey('weight_kg')) {
      context.handle(
        _weightKgMeta,
        weightKg.isAcceptableOrUnknown(data['weight_kg']!, _weightKgMeta),
      );
    }
    if (data.containsKey('workout_flag')) {
      context.handle(
        _workoutFlagMeta,
        workoutFlag.isAcceptableOrUnknown(
          data['workout_flag']!,
          _workoutFlagMeta,
        ),
      );
    }
    if (data.containsKey('workout_type')) {
      context.handle(
        _workoutTypeMeta,
        workoutType.isAcceptableOrUnknown(
          data['workout_type']!,
          _workoutTypeMeta,
        ),
      );
    }
    if (data.containsKey('notes_md')) {
      context.handle(
        _notesMdMeta,
        notesMd.isAcceptableOrUnknown(data['notes_md']!, _notesMdMeta),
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
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {dateKey};
  @override
  HealthDailyLog map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return HealthDailyLog(
      dateKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date_key'],
      )!,
      sleepHours: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}sleep_hours'],
      ),
      sleepQuality: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sleep_quality'],
      ),
      mood: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}mood'],
      ),
      energy: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}energy'],
      ),
      weightKg: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}weight_kg'],
      ),
      workoutFlag: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}workout_flag'],
      )!,
      workoutType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}workout_type'],
      ),
      notesMd: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes_md'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
    );
  }

  @override
  $HealthDailyLogsTable createAlias(String alias) {
    return $HealthDailyLogsTable(attachedDatabase, alias);
  }
}

class HealthDailyLog extends DataClass implements Insertable<HealthDailyLog> {
  final String dateKey;
  final double? sleepHours;
  final int? sleepQuality;
  final int? mood;
  final int? energy;
  final double? weightKg;
  final bool workoutFlag;
  final String? workoutType;
  final String? notesMd;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;
  const HealthDailyLog({
    required this.dateKey,
    this.sleepHours,
    this.sleepQuality,
    this.mood,
    this.energy,
    this.weightKg,
    required this.workoutFlag,
    this.workoutType,
    this.notesMd,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['date_key'] = Variable<String>(dateKey);
    if (!nullToAbsent || sleepHours != null) {
      map['sleep_hours'] = Variable<double>(sleepHours);
    }
    if (!nullToAbsent || sleepQuality != null) {
      map['sleep_quality'] = Variable<int>(sleepQuality);
    }
    if (!nullToAbsent || mood != null) {
      map['mood'] = Variable<int>(mood);
    }
    if (!nullToAbsent || energy != null) {
      map['energy'] = Variable<int>(energy);
    }
    if (!nullToAbsent || weightKg != null) {
      map['weight_kg'] = Variable<double>(weightKg);
    }
    map['workout_flag'] = Variable<bool>(workoutFlag);
    if (!nullToAbsent || workoutType != null) {
      map['workout_type'] = Variable<String>(workoutType);
    }
    if (!nullToAbsent || notesMd != null) {
      map['notes_md'] = Variable<String>(notesMd);
    }
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    return map;
  }

  HealthDailyLogsCompanion toCompanion(bool nullToAbsent) {
    return HealthDailyLogsCompanion(
      dateKey: Value(dateKey),
      sleepHours: sleepHours == null && nullToAbsent
          ? const Value.absent()
          : Value(sleepHours),
      sleepQuality: sleepQuality == null && nullToAbsent
          ? const Value.absent()
          : Value(sleepQuality),
      mood: mood == null && nullToAbsent ? const Value.absent() : Value(mood),
      energy: energy == null && nullToAbsent
          ? const Value.absent()
          : Value(energy),
      weightKg: weightKg == null && nullToAbsent
          ? const Value.absent()
          : Value(weightKg),
      workoutFlag: Value(workoutFlag),
      workoutType: workoutType == null && nullToAbsent
          ? const Value.absent()
          : Value(workoutType),
      notesMd: notesMd == null && nullToAbsent
          ? const Value.absent()
          : Value(notesMd),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory HealthDailyLog.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return HealthDailyLog(
      dateKey: serializer.fromJson<String>(json['dateKey']),
      sleepHours: serializer.fromJson<double?>(json['sleepHours']),
      sleepQuality: serializer.fromJson<int?>(json['sleepQuality']),
      mood: serializer.fromJson<int?>(json['mood']),
      energy: serializer.fromJson<int?>(json['energy']),
      weightKg: serializer.fromJson<double?>(json['weightKg']),
      workoutFlag: serializer.fromJson<bool>(json['workoutFlag']),
      workoutType: serializer.fromJson<String?>(json['workoutType']),
      notesMd: serializer.fromJson<String?>(json['notesMd']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'dateKey': serializer.toJson<String>(dateKey),
      'sleepHours': serializer.toJson<double?>(sleepHours),
      'sleepQuality': serializer.toJson<int?>(sleepQuality),
      'mood': serializer.toJson<int?>(mood),
      'energy': serializer.toJson<int?>(energy),
      'weightKg': serializer.toJson<double?>(weightKg),
      'workoutFlag': serializer.toJson<bool>(workoutFlag),
      'workoutType': serializer.toJson<String?>(workoutType),
      'notesMd': serializer.toJson<String?>(notesMd),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
      'deletedAt': serializer.toJson<int?>(deletedAt),
    };
  }

  HealthDailyLog copyWith({
    String? dateKey,
    Value<double?> sleepHours = const Value.absent(),
    Value<int?> sleepQuality = const Value.absent(),
    Value<int?> mood = const Value.absent(),
    Value<int?> energy = const Value.absent(),
    Value<double?> weightKg = const Value.absent(),
    bool? workoutFlag,
    Value<String?> workoutType = const Value.absent(),
    Value<String?> notesMd = const Value.absent(),
    int? createdAt,
    int? updatedAt,
    Value<int?> deletedAt = const Value.absent(),
  }) => HealthDailyLog(
    dateKey: dateKey ?? this.dateKey,
    sleepHours: sleepHours.present ? sleepHours.value : this.sleepHours,
    sleepQuality: sleepQuality.present ? sleepQuality.value : this.sleepQuality,
    mood: mood.present ? mood.value : this.mood,
    energy: energy.present ? energy.value : this.energy,
    weightKg: weightKg.present ? weightKg.value : this.weightKg,
    workoutFlag: workoutFlag ?? this.workoutFlag,
    workoutType: workoutType.present ? workoutType.value : this.workoutType,
    notesMd: notesMd.present ? notesMd.value : this.notesMd,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  HealthDailyLog copyWithCompanion(HealthDailyLogsCompanion data) {
    return HealthDailyLog(
      dateKey: data.dateKey.present ? data.dateKey.value : this.dateKey,
      sleepHours: data.sleepHours.present
          ? data.sleepHours.value
          : this.sleepHours,
      sleepQuality: data.sleepQuality.present
          ? data.sleepQuality.value
          : this.sleepQuality,
      mood: data.mood.present ? data.mood.value : this.mood,
      energy: data.energy.present ? data.energy.value : this.energy,
      weightKg: data.weightKg.present ? data.weightKg.value : this.weightKg,
      workoutFlag: data.workoutFlag.present
          ? data.workoutFlag.value
          : this.workoutFlag,
      workoutType: data.workoutType.present
          ? data.workoutType.value
          : this.workoutType,
      notesMd: data.notesMd.present ? data.notesMd.value : this.notesMd,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('HealthDailyLog(')
          ..write('dateKey: $dateKey, ')
          ..write('sleepHours: $sleepHours, ')
          ..write('sleepQuality: $sleepQuality, ')
          ..write('mood: $mood, ')
          ..write('energy: $energy, ')
          ..write('weightKg: $weightKg, ')
          ..write('workoutFlag: $workoutFlag, ')
          ..write('workoutType: $workoutType, ')
          ..write('notesMd: $notesMd, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    dateKey,
    sleepHours,
    sleepQuality,
    mood,
    energy,
    weightKg,
    workoutFlag,
    workoutType,
    notesMd,
    createdAt,
    updatedAt,
    deletedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is HealthDailyLog &&
          other.dateKey == this.dateKey &&
          other.sleepHours == this.sleepHours &&
          other.sleepQuality == this.sleepQuality &&
          other.mood == this.mood &&
          other.energy == this.energy &&
          other.weightKg == this.weightKg &&
          other.workoutFlag == this.workoutFlag &&
          other.workoutType == this.workoutType &&
          other.notesMd == this.notesMd &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt);
}

class HealthDailyLogsCompanion extends UpdateCompanion<HealthDailyLog> {
  final Value<String> dateKey;
  final Value<double?> sleepHours;
  final Value<int?> sleepQuality;
  final Value<int?> mood;
  final Value<int?> energy;
  final Value<double?> weightKg;
  final Value<bool> workoutFlag;
  final Value<String?> workoutType;
  final Value<String?> notesMd;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int?> deletedAt;
  final Value<int> rowid;
  const HealthDailyLogsCompanion({
    this.dateKey = const Value.absent(),
    this.sleepHours = const Value.absent(),
    this.sleepQuality = const Value.absent(),
    this.mood = const Value.absent(),
    this.energy = const Value.absent(),
    this.weightKg = const Value.absent(),
    this.workoutFlag = const Value.absent(),
    this.workoutType = const Value.absent(),
    this.notesMd = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  HealthDailyLogsCompanion.insert({
    required String dateKey,
    this.sleepHours = const Value.absent(),
    this.sleepQuality = const Value.absent(),
    this.mood = const Value.absent(),
    this.energy = const Value.absent(),
    this.weightKg = const Value.absent(),
    this.workoutFlag = const Value.absent(),
    this.workoutType = const Value.absent(),
    this.notesMd = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : dateKey = Value(dateKey),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<HealthDailyLog> custom({
    Expression<String>? dateKey,
    Expression<double>? sleepHours,
    Expression<int>? sleepQuality,
    Expression<int>? mood,
    Expression<int>? energy,
    Expression<double>? weightKg,
    Expression<bool>? workoutFlag,
    Expression<String>? workoutType,
    Expression<String>? notesMd,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (dateKey != null) 'date_key': dateKey,
      if (sleepHours != null) 'sleep_hours': sleepHours,
      if (sleepQuality != null) 'sleep_quality': sleepQuality,
      if (mood != null) 'mood': mood,
      if (energy != null) 'energy': energy,
      if (weightKg != null) 'weight_kg': weightKg,
      if (workoutFlag != null) 'workout_flag': workoutFlag,
      if (workoutType != null) 'workout_type': workoutType,
      if (notesMd != null) 'notes_md': notesMd,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  HealthDailyLogsCompanion copyWith({
    Value<String>? dateKey,
    Value<double?>? sleepHours,
    Value<int?>? sleepQuality,
    Value<int?>? mood,
    Value<int?>? energy,
    Value<double?>? weightKg,
    Value<bool>? workoutFlag,
    Value<String?>? workoutType,
    Value<String?>? notesMd,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int?>? deletedAt,
    Value<int>? rowid,
  }) {
    return HealthDailyLogsCompanion(
      dateKey: dateKey ?? this.dateKey,
      sleepHours: sleepHours ?? this.sleepHours,
      sleepQuality: sleepQuality ?? this.sleepQuality,
      mood: mood ?? this.mood,
      energy: energy ?? this.energy,
      weightKg: weightKg ?? this.weightKg,
      workoutFlag: workoutFlag ?? this.workoutFlag,
      workoutType: workoutType ?? this.workoutType,
      notesMd: notesMd ?? this.notesMd,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (dateKey.present) {
      map['date_key'] = Variable<String>(dateKey.value);
    }
    if (sleepHours.present) {
      map['sleep_hours'] = Variable<double>(sleepHours.value);
    }
    if (sleepQuality.present) {
      map['sleep_quality'] = Variable<int>(sleepQuality.value);
    }
    if (mood.present) {
      map['mood'] = Variable<int>(mood.value);
    }
    if (energy.present) {
      map['energy'] = Variable<int>(energy.value);
    }
    if (weightKg.present) {
      map['weight_kg'] = Variable<double>(weightKg.value);
    }
    if (workoutFlag.present) {
      map['workout_flag'] = Variable<bool>(workoutFlag.value);
    }
    if (workoutType.present) {
      map['workout_type'] = Variable<String>(workoutType.value);
    }
    if (notesMd.present) {
      map['notes_md'] = Variable<String>(notesMd.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('HealthDailyLogsCompanion(')
          ..write('dateKey: $dateKey, ')
          ..write('sleepHours: $sleepHours, ')
          ..write('sleepQuality: $sleepQuality, ')
          ..write('mood: $mood, ')
          ..write('energy: $energy, ')
          ..write('weightKg: $weightKg, ')
          ..write('workoutFlag: $workoutFlag, ')
          ..write('workoutType: $workoutType, ')
          ..write('notesMd: $notesMd, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncCursorsTable extends SyncCursors
    with TableInfo<$SyncCursorsTable, SyncCursor> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncCursorsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _filePathMeta = const VerificationMeta(
    'filePath',
  );
  @override
  late final GeneratedColumn<String> filePath = GeneratedColumn<String>(
    'file_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _byteOffsetMeta = const VerificationMeta(
    'byteOffset',
  );
  @override
  late final GeneratedColumn<int> byteOffset = GeneratedColumn<int>(
    'byte_offset',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastModifiedMsMeta = const VerificationMeta(
    'lastModifiedMs',
  );
  @override
  late final GeneratedColumn<int> lastModifiedMs = GeneratedColumn<int>(
    'last_modified_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [filePath, byteOffset, lastModifiedMs];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_cursors';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncCursor> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('file_path')) {
      context.handle(
        _filePathMeta,
        filePath.isAcceptableOrUnknown(data['file_path']!, _filePathMeta),
      );
    } else if (isInserting) {
      context.missing(_filePathMeta);
    }
    if (data.containsKey('byte_offset')) {
      context.handle(
        _byteOffsetMeta,
        byteOffset.isAcceptableOrUnknown(data['byte_offset']!, _byteOffsetMeta),
      );
    }
    if (data.containsKey('last_modified_ms')) {
      context.handle(
        _lastModifiedMsMeta,
        lastModifiedMs.isAcceptableOrUnknown(
          data['last_modified_ms']!,
          _lastModifiedMsMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {filePath};
  @override
  SyncCursor map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncCursor(
      filePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_path'],
      )!,
      byteOffset: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}byte_offset'],
      )!,
      lastModifiedMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_modified_ms'],
      )!,
    );
  }

  @override
  $SyncCursorsTable createAlias(String alias) {
    return $SyncCursorsTable(attachedDatabase, alias);
  }
}

class SyncCursor extends DataClass implements Insertable<SyncCursor> {
  final String filePath;
  final int byteOffset;
  final int lastModifiedMs;
  const SyncCursor({
    required this.filePath,
    required this.byteOffset,
    required this.lastModifiedMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['file_path'] = Variable<String>(filePath);
    map['byte_offset'] = Variable<int>(byteOffset);
    map['last_modified_ms'] = Variable<int>(lastModifiedMs);
    return map;
  }

  SyncCursorsCompanion toCompanion(bool nullToAbsent) {
    return SyncCursorsCompanion(
      filePath: Value(filePath),
      byteOffset: Value(byteOffset),
      lastModifiedMs: Value(lastModifiedMs),
    );
  }

  factory SyncCursor.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncCursor(
      filePath: serializer.fromJson<String>(json['filePath']),
      byteOffset: serializer.fromJson<int>(json['byteOffset']),
      lastModifiedMs: serializer.fromJson<int>(json['lastModifiedMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'filePath': serializer.toJson<String>(filePath),
      'byteOffset': serializer.toJson<int>(byteOffset),
      'lastModifiedMs': serializer.toJson<int>(lastModifiedMs),
    };
  }

  SyncCursor copyWith({
    String? filePath,
    int? byteOffset,
    int? lastModifiedMs,
  }) => SyncCursor(
    filePath: filePath ?? this.filePath,
    byteOffset: byteOffset ?? this.byteOffset,
    lastModifiedMs: lastModifiedMs ?? this.lastModifiedMs,
  );
  SyncCursor copyWithCompanion(SyncCursorsCompanion data) {
    return SyncCursor(
      filePath: data.filePath.present ? data.filePath.value : this.filePath,
      byteOffset: data.byteOffset.present
          ? data.byteOffset.value
          : this.byteOffset,
      lastModifiedMs: data.lastModifiedMs.present
          ? data.lastModifiedMs.value
          : this.lastModifiedMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncCursor(')
          ..write('filePath: $filePath, ')
          ..write('byteOffset: $byteOffset, ')
          ..write('lastModifiedMs: $lastModifiedMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(filePath, byteOffset, lastModifiedMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncCursor &&
          other.filePath == this.filePath &&
          other.byteOffset == this.byteOffset &&
          other.lastModifiedMs == this.lastModifiedMs);
}

class SyncCursorsCompanion extends UpdateCompanion<SyncCursor> {
  final Value<String> filePath;
  final Value<int> byteOffset;
  final Value<int> lastModifiedMs;
  final Value<int> rowid;
  const SyncCursorsCompanion({
    this.filePath = const Value.absent(),
    this.byteOffset = const Value.absent(),
    this.lastModifiedMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncCursorsCompanion.insert({
    required String filePath,
    this.byteOffset = const Value.absent(),
    this.lastModifiedMs = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : filePath = Value(filePath);
  static Insertable<SyncCursor> custom({
    Expression<String>? filePath,
    Expression<int>? byteOffset,
    Expression<int>? lastModifiedMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (filePath != null) 'file_path': filePath,
      if (byteOffset != null) 'byte_offset': byteOffset,
      if (lastModifiedMs != null) 'last_modified_ms': lastModifiedMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncCursorsCompanion copyWith({
    Value<String>? filePath,
    Value<int>? byteOffset,
    Value<int>? lastModifiedMs,
    Value<int>? rowid,
  }) {
    return SyncCursorsCompanion(
      filePath: filePath ?? this.filePath,
      byteOffset: byteOffset ?? this.byteOffset,
      lastModifiedMs: lastModifiedMs ?? this.lastModifiedMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (filePath.present) {
      map['file_path'] = Variable<String>(filePath.value);
    }
    if (byteOffset.present) {
      map['byte_offset'] = Variable<int>(byteOffset.value);
    }
    if (lastModifiedMs.present) {
      map['last_modified_ms'] = Variable<int>(lastModifiedMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncCursorsCompanion(')
          ..write('filePath: $filePath, ')
          ..write('byteOffset: $byteOffset, ')
          ..write('lastModifiedMs: $lastModifiedMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AppliedEventsTable extends AppliedEvents
    with TableInfo<$AppliedEventsTable, AppliedEvent> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppliedEventsTable(this.attachedDatabase, [this._alias]);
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
  List<GeneratedColumn> get $columns => [eventId, appliedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'applied_events';
  @override
  VerificationContext validateIntegrity(
    Insertable<AppliedEvent> instance, {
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
  Set<GeneratedColumn> get $primaryKey => {eventId};
  @override
  AppliedEvent map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AppliedEvent(
      eventId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}event_id'],
      )!,
      appliedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}applied_at'],
      )!,
    );
  }

  @override
  $AppliedEventsTable createAlias(String alias) {
    return $AppliedEventsTable(attachedDatabase, alias);
  }
}

class AppliedEvent extends DataClass implements Insertable<AppliedEvent> {
  final String eventId;
  final int appliedAt;
  const AppliedEvent({required this.eventId, required this.appliedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['event_id'] = Variable<String>(eventId);
    map['applied_at'] = Variable<int>(appliedAt);
    return map;
  }

  AppliedEventsCompanion toCompanion(bool nullToAbsent) {
    return AppliedEventsCompanion(
      eventId: Value(eventId),
      appliedAt: Value(appliedAt),
    );
  }

  factory AppliedEvent.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AppliedEvent(
      eventId: serializer.fromJson<String>(json['eventId']),
      appliedAt: serializer.fromJson<int>(json['appliedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'eventId': serializer.toJson<String>(eventId),
      'appliedAt': serializer.toJson<int>(appliedAt),
    };
  }

  AppliedEvent copyWith({String? eventId, int? appliedAt}) => AppliedEvent(
    eventId: eventId ?? this.eventId,
    appliedAt: appliedAt ?? this.appliedAt,
  );
  AppliedEvent copyWithCompanion(AppliedEventsCompanion data) {
    return AppliedEvent(
      eventId: data.eventId.present ? data.eventId.value : this.eventId,
      appliedAt: data.appliedAt.present ? data.appliedAt.value : this.appliedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AppliedEvent(')
          ..write('eventId: $eventId, ')
          ..write('appliedAt: $appliedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(eventId, appliedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AppliedEvent &&
          other.eventId == this.eventId &&
          other.appliedAt == this.appliedAt);
}

class AppliedEventsCompanion extends UpdateCompanion<AppliedEvent> {
  final Value<String> eventId;
  final Value<int> appliedAt;
  final Value<int> rowid;
  const AppliedEventsCompanion({
    this.eventId = const Value.absent(),
    this.appliedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AppliedEventsCompanion.insert({
    required String eventId,
    required int appliedAt,
    this.rowid = const Value.absent(),
  }) : eventId = Value(eventId),
       appliedAt = Value(appliedAt);
  static Insertable<AppliedEvent> custom({
    Expression<String>? eventId,
    Expression<int>? appliedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (eventId != null) 'event_id': eventId,
      if (appliedAt != null) 'applied_at': appliedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AppliedEventsCompanion copyWith({
    Value<String>? eventId,
    Value<int>? appliedAt,
    Value<int>? rowid,
  }) {
    return AppliedEventsCompanion(
      eventId: eventId ?? this.eventId,
      appliedAt: appliedAt ?? this.appliedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (eventId.present) {
      map['event_id'] = Variable<String>(eventId.value);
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
    return (StringBuffer('AppliedEventsCompanion(')
          ..write('eventId: $eventId, ')
          ..write('appliedAt: $appliedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FieldClocksTable extends FieldClocks
    with TableInfo<$FieldClocksTable, FieldClock> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FieldClocksTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _fieldNameMeta = const VerificationMeta(
    'fieldName',
  );
  @override
  late final GeneratedColumn<String> fieldName = GeneratedColumn<String>(
    'field_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hlcMeta = const VerificationMeta('hlc');
  @override
  late final GeneratedColumn<String> hlc = GeneratedColumn<String>(
    'hlc',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [entityType, entityId, fieldName, hlc];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'field_clocks';
  @override
  VerificationContext validateIntegrity(
    Insertable<FieldClock> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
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
    if (data.containsKey('field_name')) {
      context.handle(
        _fieldNameMeta,
        fieldName.isAcceptableOrUnknown(data['field_name']!, _fieldNameMeta),
      );
    } else if (isInserting) {
      context.missing(_fieldNameMeta);
    }
    if (data.containsKey('hlc')) {
      context.handle(
        _hlcMeta,
        hlc.isAcceptableOrUnknown(data['hlc']!, _hlcMeta),
      );
    } else if (isInserting) {
      context.missing(_hlcMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {entityType, entityId, fieldName};
  @override
  FieldClock map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FieldClock(
      entityType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_type'],
      )!,
      entityId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_id'],
      )!,
      fieldName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}field_name'],
      )!,
      hlc: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hlc'],
      )!,
    );
  }

  @override
  $FieldClocksTable createAlias(String alias) {
    return $FieldClocksTable(attachedDatabase, alias);
  }
}

class FieldClock extends DataClass implements Insertable<FieldClock> {
  final String entityType;
  final String entityId;
  final String fieldName;
  final String hlc;
  const FieldClock({
    required this.entityType,
    required this.entityId,
    required this.fieldName,
    required this.hlc,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['entity_type'] = Variable<String>(entityType);
    map['entity_id'] = Variable<String>(entityId);
    map['field_name'] = Variable<String>(fieldName);
    map['hlc'] = Variable<String>(hlc);
    return map;
  }

  FieldClocksCompanion toCompanion(bool nullToAbsent) {
    return FieldClocksCompanion(
      entityType: Value(entityType),
      entityId: Value(entityId),
      fieldName: Value(fieldName),
      hlc: Value(hlc),
    );
  }

  factory FieldClock.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FieldClock(
      entityType: serializer.fromJson<String>(json['entityType']),
      entityId: serializer.fromJson<String>(json['entityId']),
      fieldName: serializer.fromJson<String>(json['fieldName']),
      hlc: serializer.fromJson<String>(json['hlc']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'entityType': serializer.toJson<String>(entityType),
      'entityId': serializer.toJson<String>(entityId),
      'fieldName': serializer.toJson<String>(fieldName),
      'hlc': serializer.toJson<String>(hlc),
    };
  }

  FieldClock copyWith({
    String? entityType,
    String? entityId,
    String? fieldName,
    String? hlc,
  }) => FieldClock(
    entityType: entityType ?? this.entityType,
    entityId: entityId ?? this.entityId,
    fieldName: fieldName ?? this.fieldName,
    hlc: hlc ?? this.hlc,
  );
  FieldClock copyWithCompanion(FieldClocksCompanion data) {
    return FieldClock(
      entityType: data.entityType.present
          ? data.entityType.value
          : this.entityType,
      entityId: data.entityId.present ? data.entityId.value : this.entityId,
      fieldName: data.fieldName.present ? data.fieldName.value : this.fieldName,
      hlc: data.hlc.present ? data.hlc.value : this.hlc,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FieldClock(')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId, ')
          ..write('fieldName: $fieldName, ')
          ..write('hlc: $hlc')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(entityType, entityId, fieldName, hlc);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FieldClock &&
          other.entityType == this.entityType &&
          other.entityId == this.entityId &&
          other.fieldName == this.fieldName &&
          other.hlc == this.hlc);
}

class FieldClocksCompanion extends UpdateCompanion<FieldClock> {
  final Value<String> entityType;
  final Value<String> entityId;
  final Value<String> fieldName;
  final Value<String> hlc;
  final Value<int> rowid;
  const FieldClocksCompanion({
    this.entityType = const Value.absent(),
    this.entityId = const Value.absent(),
    this.fieldName = const Value.absent(),
    this.hlc = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FieldClocksCompanion.insert({
    required String entityType,
    required String entityId,
    required String fieldName,
    required String hlc,
    this.rowid = const Value.absent(),
  }) : entityType = Value(entityType),
       entityId = Value(entityId),
       fieldName = Value(fieldName),
       hlc = Value(hlc);
  static Insertable<FieldClock> custom({
    Expression<String>? entityType,
    Expression<String>? entityId,
    Expression<String>? fieldName,
    Expression<String>? hlc,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (entityType != null) 'entity_type': entityType,
      if (entityId != null) 'entity_id': entityId,
      if (fieldName != null) 'field_name': fieldName,
      if (hlc != null) 'hlc': hlc,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FieldClocksCompanion copyWith({
    Value<String>? entityType,
    Value<String>? entityId,
    Value<String>? fieldName,
    Value<String>? hlc,
    Value<int>? rowid,
  }) {
    return FieldClocksCompanion(
      entityType: entityType ?? this.entityType,
      entityId: entityId ?? this.entityId,
      fieldName: fieldName ?? this.fieldName,
      hlc: hlc ?? this.hlc,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (entityType.present) {
      map['entity_type'] = Variable<String>(entityType.value);
    }
    if (entityId.present) {
      map['entity_id'] = Variable<String>(entityId.value);
    }
    if (fieldName.present) {
      map['field_name'] = Variable<String>(fieldName.value);
    }
    if (hlc.present) {
      map['hlc'] = Variable<String>(hlc.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FieldClocksCompanion(')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId, ')
          ..write('fieldName: $fieldName, ')
          ..write('hlc: $hlc, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ProjectMembersTable extends ProjectMembers
    with TableInfo<$ProjectMembersTable, ProjectMember> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ProjectMembersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _projectIdMeta = const VerificationMeta(
    'projectId',
  );
  @override
  late final GeneratedColumn<String> projectId = GeneratedColumn<String>(
    'project_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nicknameMeta = const VerificationMeta(
    'nickname',
  );
  @override
  late final GeneratedColumn<String> nickname = GeneratedColumn<String>(
    'nickname',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isOwnerMeta = const VerificationMeta(
    'isOwner',
  );
  @override
  late final GeneratedColumn<bool> isOwner = GeneratedColumn<bool>(
    'is_owner',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_owner" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _canViewOthersMeta = const VerificationMeta(
    'canViewOthers',
  );
  @override
  late final GeneratedColumn<bool> canViewOthers = GeneratedColumn<bool>(
    'can_view_others',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("can_view_others" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _canCreateMeta = const VerificationMeta(
    'canCreate',
  );
  @override
  late final GeneratedColumn<bool> canCreate = GeneratedColumn<bool>(
    'can_create',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("can_create" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _canEditMeta = const VerificationMeta(
    'canEdit',
  );
  @override
  late final GeneratedColumn<bool> canEdit = GeneratedColumn<bool>(
    'can_edit',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("can_edit" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _canDeleteMeta = const VerificationMeta(
    'canDelete',
  );
  @override
  late final GeneratedColumn<bool> canDelete = GeneratedColumn<bool>(
    'can_delete',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("can_delete" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _canAssignMeta = const VerificationMeta(
    'canAssign',
  );
  @override
  late final GeneratedColumn<bool> canAssign = GeneratedColumn<bool>(
    'can_assign',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("can_assign" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _canManageSectionsMeta = const VerificationMeta(
    'canManageSections',
  );
  @override
  late final GeneratedColumn<bool> canManageSections = GeneratedColumn<bool>(
    'can_manage_sections',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("can_manage_sections" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _inviteVersionMeta = const VerificationMeta(
    'inviteVersion',
  );
  @override
  late final GeneratedColumn<int> inviteVersion = GeneratedColumn<int>(
    'invite_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _isRemovedMeta = const VerificationMeta(
    'isRemoved',
  );
  @override
  late final GeneratedColumn<bool> isRemoved = GeneratedColumn<bool>(
    'is_removed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_removed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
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
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    projectId,
    nickname,
    isOwner,
    canViewOthers,
    canCreate,
    canEdit,
    canDelete,
    canAssign,
    canManageSections,
    inviteVersion,
    isRemoved,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'project_members';
  @override
  VerificationContext validateIntegrity(
    Insertable<ProjectMember> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('project_id')) {
      context.handle(
        _projectIdMeta,
        projectId.isAcceptableOrUnknown(data['project_id']!, _projectIdMeta),
      );
    } else if (isInserting) {
      context.missing(_projectIdMeta);
    }
    if (data.containsKey('nickname')) {
      context.handle(
        _nicknameMeta,
        nickname.isAcceptableOrUnknown(data['nickname']!, _nicknameMeta),
      );
    } else if (isInserting) {
      context.missing(_nicknameMeta);
    }
    if (data.containsKey('is_owner')) {
      context.handle(
        _isOwnerMeta,
        isOwner.isAcceptableOrUnknown(data['is_owner']!, _isOwnerMeta),
      );
    }
    if (data.containsKey('can_view_others')) {
      context.handle(
        _canViewOthersMeta,
        canViewOthers.isAcceptableOrUnknown(
          data['can_view_others']!,
          _canViewOthersMeta,
        ),
      );
    }
    if (data.containsKey('can_create')) {
      context.handle(
        _canCreateMeta,
        canCreate.isAcceptableOrUnknown(data['can_create']!, _canCreateMeta),
      );
    }
    if (data.containsKey('can_edit')) {
      context.handle(
        _canEditMeta,
        canEdit.isAcceptableOrUnknown(data['can_edit']!, _canEditMeta),
      );
    }
    if (data.containsKey('can_delete')) {
      context.handle(
        _canDeleteMeta,
        canDelete.isAcceptableOrUnknown(data['can_delete']!, _canDeleteMeta),
      );
    }
    if (data.containsKey('can_assign')) {
      context.handle(
        _canAssignMeta,
        canAssign.isAcceptableOrUnknown(data['can_assign']!, _canAssignMeta),
      );
    }
    if (data.containsKey('can_manage_sections')) {
      context.handle(
        _canManageSectionsMeta,
        canManageSections.isAcceptableOrUnknown(
          data['can_manage_sections']!,
          _canManageSectionsMeta,
        ),
      );
    }
    if (data.containsKey('invite_version')) {
      context.handle(
        _inviteVersionMeta,
        inviteVersion.isAcceptableOrUnknown(
          data['invite_version']!,
          _inviteVersionMeta,
        ),
      );
    }
    if (data.containsKey('is_removed')) {
      context.handle(
        _isRemovedMeta,
        isRemoved.isAcceptableOrUnknown(data['is_removed']!, _isRemovedMeta),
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
  ProjectMember map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ProjectMember(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      projectId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}project_id'],
      )!,
      nickname: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nickname'],
      )!,
      isOwner: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_owner'],
      )!,
      canViewOthers: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}can_view_others'],
      )!,
      canCreate: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}can_create'],
      )!,
      canEdit: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}can_edit'],
      )!,
      canDelete: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}can_delete'],
      )!,
      canAssign: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}can_assign'],
      )!,
      canManageSections: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}can_manage_sections'],
      )!,
      inviteVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}invite_version'],
      )!,
      isRemoved: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_removed'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $ProjectMembersTable createAlias(String alias) {
    return $ProjectMembersTable(attachedDatabase, alias);
  }
}

class ProjectMember extends DataClass implements Insertable<ProjectMember> {
  final String id;
  final String projectId;
  final String nickname;
  final bool isOwner;
  final bool canViewOthers;
  final bool canCreate;
  final bool canEdit;
  final bool canDelete;
  final bool canAssign;
  final bool canManageSections;
  final int inviteVersion;
  final bool isRemoved;
  final int createdAt;
  final int updatedAt;
  const ProjectMember({
    required this.id,
    required this.projectId,
    required this.nickname,
    required this.isOwner,
    required this.canViewOthers,
    required this.canCreate,
    required this.canEdit,
    required this.canDelete,
    required this.canAssign,
    required this.canManageSections,
    required this.inviteVersion,
    required this.isRemoved,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['project_id'] = Variable<String>(projectId);
    map['nickname'] = Variable<String>(nickname);
    map['is_owner'] = Variable<bool>(isOwner);
    map['can_view_others'] = Variable<bool>(canViewOthers);
    map['can_create'] = Variable<bool>(canCreate);
    map['can_edit'] = Variable<bool>(canEdit);
    map['can_delete'] = Variable<bool>(canDelete);
    map['can_assign'] = Variable<bool>(canAssign);
    map['can_manage_sections'] = Variable<bool>(canManageSections);
    map['invite_version'] = Variable<int>(inviteVersion);
    map['is_removed'] = Variable<bool>(isRemoved);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  ProjectMembersCompanion toCompanion(bool nullToAbsent) {
    return ProjectMembersCompanion(
      id: Value(id),
      projectId: Value(projectId),
      nickname: Value(nickname),
      isOwner: Value(isOwner),
      canViewOthers: Value(canViewOthers),
      canCreate: Value(canCreate),
      canEdit: Value(canEdit),
      canDelete: Value(canDelete),
      canAssign: Value(canAssign),
      canManageSections: Value(canManageSections),
      inviteVersion: Value(inviteVersion),
      isRemoved: Value(isRemoved),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory ProjectMember.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ProjectMember(
      id: serializer.fromJson<String>(json['id']),
      projectId: serializer.fromJson<String>(json['projectId']),
      nickname: serializer.fromJson<String>(json['nickname']),
      isOwner: serializer.fromJson<bool>(json['isOwner']),
      canViewOthers: serializer.fromJson<bool>(json['canViewOthers']),
      canCreate: serializer.fromJson<bool>(json['canCreate']),
      canEdit: serializer.fromJson<bool>(json['canEdit']),
      canDelete: serializer.fromJson<bool>(json['canDelete']),
      canAssign: serializer.fromJson<bool>(json['canAssign']),
      canManageSections: serializer.fromJson<bool>(json['canManageSections']),
      inviteVersion: serializer.fromJson<int>(json['inviteVersion']),
      isRemoved: serializer.fromJson<bool>(json['isRemoved']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'projectId': serializer.toJson<String>(projectId),
      'nickname': serializer.toJson<String>(nickname),
      'isOwner': serializer.toJson<bool>(isOwner),
      'canViewOthers': serializer.toJson<bool>(canViewOthers),
      'canCreate': serializer.toJson<bool>(canCreate),
      'canEdit': serializer.toJson<bool>(canEdit),
      'canDelete': serializer.toJson<bool>(canDelete),
      'canAssign': serializer.toJson<bool>(canAssign),
      'canManageSections': serializer.toJson<bool>(canManageSections),
      'inviteVersion': serializer.toJson<int>(inviteVersion),
      'isRemoved': serializer.toJson<bool>(isRemoved),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  ProjectMember copyWith({
    String? id,
    String? projectId,
    String? nickname,
    bool? isOwner,
    bool? canViewOthers,
    bool? canCreate,
    bool? canEdit,
    bool? canDelete,
    bool? canAssign,
    bool? canManageSections,
    int? inviteVersion,
    bool? isRemoved,
    int? createdAt,
    int? updatedAt,
  }) => ProjectMember(
    id: id ?? this.id,
    projectId: projectId ?? this.projectId,
    nickname: nickname ?? this.nickname,
    isOwner: isOwner ?? this.isOwner,
    canViewOthers: canViewOthers ?? this.canViewOthers,
    canCreate: canCreate ?? this.canCreate,
    canEdit: canEdit ?? this.canEdit,
    canDelete: canDelete ?? this.canDelete,
    canAssign: canAssign ?? this.canAssign,
    canManageSections: canManageSections ?? this.canManageSections,
    inviteVersion: inviteVersion ?? this.inviteVersion,
    isRemoved: isRemoved ?? this.isRemoved,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  ProjectMember copyWithCompanion(ProjectMembersCompanion data) {
    return ProjectMember(
      id: data.id.present ? data.id.value : this.id,
      projectId: data.projectId.present ? data.projectId.value : this.projectId,
      nickname: data.nickname.present ? data.nickname.value : this.nickname,
      isOwner: data.isOwner.present ? data.isOwner.value : this.isOwner,
      canViewOthers: data.canViewOthers.present
          ? data.canViewOthers.value
          : this.canViewOthers,
      canCreate: data.canCreate.present ? data.canCreate.value : this.canCreate,
      canEdit: data.canEdit.present ? data.canEdit.value : this.canEdit,
      canDelete: data.canDelete.present ? data.canDelete.value : this.canDelete,
      canAssign: data.canAssign.present ? data.canAssign.value : this.canAssign,
      canManageSections: data.canManageSections.present
          ? data.canManageSections.value
          : this.canManageSections,
      inviteVersion: data.inviteVersion.present
          ? data.inviteVersion.value
          : this.inviteVersion,
      isRemoved: data.isRemoved.present ? data.isRemoved.value : this.isRemoved,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ProjectMember(')
          ..write('id: $id, ')
          ..write('projectId: $projectId, ')
          ..write('nickname: $nickname, ')
          ..write('isOwner: $isOwner, ')
          ..write('canViewOthers: $canViewOthers, ')
          ..write('canCreate: $canCreate, ')
          ..write('canEdit: $canEdit, ')
          ..write('canDelete: $canDelete, ')
          ..write('canAssign: $canAssign, ')
          ..write('canManageSections: $canManageSections, ')
          ..write('inviteVersion: $inviteVersion, ')
          ..write('isRemoved: $isRemoved, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    projectId,
    nickname,
    isOwner,
    canViewOthers,
    canCreate,
    canEdit,
    canDelete,
    canAssign,
    canManageSections,
    inviteVersion,
    isRemoved,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ProjectMember &&
          other.id == this.id &&
          other.projectId == this.projectId &&
          other.nickname == this.nickname &&
          other.isOwner == this.isOwner &&
          other.canViewOthers == this.canViewOthers &&
          other.canCreate == this.canCreate &&
          other.canEdit == this.canEdit &&
          other.canDelete == this.canDelete &&
          other.canAssign == this.canAssign &&
          other.canManageSections == this.canManageSections &&
          other.inviteVersion == this.inviteVersion &&
          other.isRemoved == this.isRemoved &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class ProjectMembersCompanion extends UpdateCompanion<ProjectMember> {
  final Value<String> id;
  final Value<String> projectId;
  final Value<String> nickname;
  final Value<bool> isOwner;
  final Value<bool> canViewOthers;
  final Value<bool> canCreate;
  final Value<bool> canEdit;
  final Value<bool> canDelete;
  final Value<bool> canAssign;
  final Value<bool> canManageSections;
  final Value<int> inviteVersion;
  final Value<bool> isRemoved;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const ProjectMembersCompanion({
    this.id = const Value.absent(),
    this.projectId = const Value.absent(),
    this.nickname = const Value.absent(),
    this.isOwner = const Value.absent(),
    this.canViewOthers = const Value.absent(),
    this.canCreate = const Value.absent(),
    this.canEdit = const Value.absent(),
    this.canDelete = const Value.absent(),
    this.canAssign = const Value.absent(),
    this.canManageSections = const Value.absent(),
    this.inviteVersion = const Value.absent(),
    this.isRemoved = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ProjectMembersCompanion.insert({
    required String id,
    required String projectId,
    required String nickname,
    this.isOwner = const Value.absent(),
    this.canViewOthers = const Value.absent(),
    this.canCreate = const Value.absent(),
    this.canEdit = const Value.absent(),
    this.canDelete = const Value.absent(),
    this.canAssign = const Value.absent(),
    this.canManageSections = const Value.absent(),
    this.inviteVersion = const Value.absent(),
    this.isRemoved = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       projectId = Value(projectId),
       nickname = Value(nickname),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<ProjectMember> custom({
    Expression<String>? id,
    Expression<String>? projectId,
    Expression<String>? nickname,
    Expression<bool>? isOwner,
    Expression<bool>? canViewOthers,
    Expression<bool>? canCreate,
    Expression<bool>? canEdit,
    Expression<bool>? canDelete,
    Expression<bool>? canAssign,
    Expression<bool>? canManageSections,
    Expression<int>? inviteVersion,
    Expression<bool>? isRemoved,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (projectId != null) 'project_id': projectId,
      if (nickname != null) 'nickname': nickname,
      if (isOwner != null) 'is_owner': isOwner,
      if (canViewOthers != null) 'can_view_others': canViewOthers,
      if (canCreate != null) 'can_create': canCreate,
      if (canEdit != null) 'can_edit': canEdit,
      if (canDelete != null) 'can_delete': canDelete,
      if (canAssign != null) 'can_assign': canAssign,
      if (canManageSections != null) 'can_manage_sections': canManageSections,
      if (inviteVersion != null) 'invite_version': inviteVersion,
      if (isRemoved != null) 'is_removed': isRemoved,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ProjectMembersCompanion copyWith({
    Value<String>? id,
    Value<String>? projectId,
    Value<String>? nickname,
    Value<bool>? isOwner,
    Value<bool>? canViewOthers,
    Value<bool>? canCreate,
    Value<bool>? canEdit,
    Value<bool>? canDelete,
    Value<bool>? canAssign,
    Value<bool>? canManageSections,
    Value<int>? inviteVersion,
    Value<bool>? isRemoved,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return ProjectMembersCompanion(
      id: id ?? this.id,
      projectId: projectId ?? this.projectId,
      nickname: nickname ?? this.nickname,
      isOwner: isOwner ?? this.isOwner,
      canViewOthers: canViewOthers ?? this.canViewOthers,
      canCreate: canCreate ?? this.canCreate,
      canEdit: canEdit ?? this.canEdit,
      canDelete: canDelete ?? this.canDelete,
      canAssign: canAssign ?? this.canAssign,
      canManageSections: canManageSections ?? this.canManageSections,
      inviteVersion: inviteVersion ?? this.inviteVersion,
      isRemoved: isRemoved ?? this.isRemoved,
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
    if (projectId.present) {
      map['project_id'] = Variable<String>(projectId.value);
    }
    if (nickname.present) {
      map['nickname'] = Variable<String>(nickname.value);
    }
    if (isOwner.present) {
      map['is_owner'] = Variable<bool>(isOwner.value);
    }
    if (canViewOthers.present) {
      map['can_view_others'] = Variable<bool>(canViewOthers.value);
    }
    if (canCreate.present) {
      map['can_create'] = Variable<bool>(canCreate.value);
    }
    if (canEdit.present) {
      map['can_edit'] = Variable<bool>(canEdit.value);
    }
    if (canDelete.present) {
      map['can_delete'] = Variable<bool>(canDelete.value);
    }
    if (canAssign.present) {
      map['can_assign'] = Variable<bool>(canAssign.value);
    }
    if (canManageSections.present) {
      map['can_manage_sections'] = Variable<bool>(canManageSections.value);
    }
    if (inviteVersion.present) {
      map['invite_version'] = Variable<int>(inviteVersion.value);
    }
    if (isRemoved.present) {
      map['is_removed'] = Variable<bool>(isRemoved.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProjectMembersCompanion(')
          ..write('id: $id, ')
          ..write('projectId: $projectId, ')
          ..write('nickname: $nickname, ')
          ..write('isOwner: $isOwner, ')
          ..write('canViewOthers: $canViewOthers, ')
          ..write('canCreate: $canCreate, ')
          ..write('canEdit: $canEdit, ')
          ..write('canDelete: $canDelete, ')
          ..write('canAssign: $canAssign, ')
          ..write('canManageSections: $canManageSections, ')
          ..write('inviteVersion: $inviteVersion, ')
          ..write('isRemoved: $isRemoved, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ProjectWebDavConfigsTable extends ProjectWebDavConfigs
    with TableInfo<$ProjectWebDavConfigsTable, ProjectWebDavConfig> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ProjectWebDavConfigsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _projectIdMeta = const VerificationMeta(
    'projectId',
  );
  @override
  late final GeneratedColumn<String> projectId = GeneratedColumn<String>(
    'project_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _presetMeta = const VerificationMeta('preset');
  @override
  late final GeneratedColumn<String> preset = GeneratedColumn<String>(
    'preset',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('custom'),
  );
  static const VerificationMeta _urlMeta = const VerificationMeta('url');
  @override
  late final GeneratedColumn<String> url = GeneratedColumn<String>(
    'url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _usernameMeta = const VerificationMeta(
    'username',
  );
  @override
  late final GeneratedColumn<String> username = GeneratedColumn<String>(
    'username',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _passwordMeta = const VerificationMeta(
    'password',
  );
  @override
  late final GeneratedColumn<String> password = GeneratedColumn<String>(
    'password',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _remoteFolderMeta = const VerificationMeta(
    'remoteFolder',
  );
  @override
  late final GeneratedColumn<String> remoteFolder = GeneratedColumn<String>(
    'remote_folder',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _inviteSecretMeta = const VerificationMeta(
    'inviteSecret',
  );
  @override
  late final GeneratedColumn<String> inviteSecret = GeneratedColumn<String>(
    'invite_secret',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastTestOkMeta = const VerificationMeta(
    'lastTestOk',
  );
  @override
  late final GeneratedColumn<bool> lastTestOk = GeneratedColumn<bool>(
    'last_test_ok',
    aliasedName,
    true,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("last_test_ok" IN (0, 1))',
    ),
  );
  static const VerificationMeta _lastTestMessageMeta = const VerificationMeta(
    'lastTestMessage',
  );
  @override
  late final GeneratedColumn<String> lastTestMessage = GeneratedColumn<String>(
    'last_test_message',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastTestedAtMeta = const VerificationMeta(
    'lastTestedAt',
  );
  @override
  late final GeneratedColumn<int> lastTestedAt = GeneratedColumn<int>(
    'last_tested_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    projectId,
    preset,
    url,
    username,
    password,
    remoteFolder,
    inviteSecret,
    lastTestOk,
    lastTestMessage,
    lastTestedAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'project_web_dav_configs';
  @override
  VerificationContext validateIntegrity(
    Insertable<ProjectWebDavConfig> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('project_id')) {
      context.handle(
        _projectIdMeta,
        projectId.isAcceptableOrUnknown(data['project_id']!, _projectIdMeta),
      );
    } else if (isInserting) {
      context.missing(_projectIdMeta);
    }
    if (data.containsKey('preset')) {
      context.handle(
        _presetMeta,
        preset.isAcceptableOrUnknown(data['preset']!, _presetMeta),
      );
    }
    if (data.containsKey('url')) {
      context.handle(
        _urlMeta,
        url.isAcceptableOrUnknown(data['url']!, _urlMeta),
      );
    }
    if (data.containsKey('username')) {
      context.handle(
        _usernameMeta,
        username.isAcceptableOrUnknown(data['username']!, _usernameMeta),
      );
    }
    if (data.containsKey('password')) {
      context.handle(
        _passwordMeta,
        password.isAcceptableOrUnknown(data['password']!, _passwordMeta),
      );
    }
    if (data.containsKey('remote_folder')) {
      context.handle(
        _remoteFolderMeta,
        remoteFolder.isAcceptableOrUnknown(
          data['remote_folder']!,
          _remoteFolderMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_remoteFolderMeta);
    }
    if (data.containsKey('invite_secret')) {
      context.handle(
        _inviteSecretMeta,
        inviteSecret.isAcceptableOrUnknown(
          data['invite_secret']!,
          _inviteSecretMeta,
        ),
      );
    }
    if (data.containsKey('last_test_ok')) {
      context.handle(
        _lastTestOkMeta,
        lastTestOk.isAcceptableOrUnknown(
          data['last_test_ok']!,
          _lastTestOkMeta,
        ),
      );
    }
    if (data.containsKey('last_test_message')) {
      context.handle(
        _lastTestMessageMeta,
        lastTestMessage.isAcceptableOrUnknown(
          data['last_test_message']!,
          _lastTestMessageMeta,
        ),
      );
    }
    if (data.containsKey('last_tested_at')) {
      context.handle(
        _lastTestedAtMeta,
        lastTestedAt.isAcceptableOrUnknown(
          data['last_tested_at']!,
          _lastTestedAtMeta,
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
  Set<GeneratedColumn> get $primaryKey => {projectId};
  @override
  ProjectWebDavConfig map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ProjectWebDavConfig(
      projectId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}project_id'],
      )!,
      preset: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}preset'],
      )!,
      url: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}url'],
      )!,
      username: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}username'],
      )!,
      password: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}password'],
      )!,
      remoteFolder: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}remote_folder'],
      )!,
      inviteSecret: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}invite_secret'],
      ),
      lastTestOk: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}last_test_ok'],
      ),
      lastTestMessage: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_test_message'],
      ),
      lastTestedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_tested_at'],
      ),
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $ProjectWebDavConfigsTable createAlias(String alias) {
    return $ProjectWebDavConfigsTable(attachedDatabase, alias);
  }
}

class ProjectWebDavConfig extends DataClass
    implements Insertable<ProjectWebDavConfig> {
  final String projectId;
  final String preset;
  final String url;
  final String username;
  final String password;
  final String remoteFolder;
  final String? inviteSecret;
  final bool? lastTestOk;
  final String? lastTestMessage;
  final int? lastTestedAt;
  final int updatedAt;
  const ProjectWebDavConfig({
    required this.projectId,
    required this.preset,
    required this.url,
    required this.username,
    required this.password,
    required this.remoteFolder,
    this.inviteSecret,
    this.lastTestOk,
    this.lastTestMessage,
    this.lastTestedAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['project_id'] = Variable<String>(projectId);
    map['preset'] = Variable<String>(preset);
    map['url'] = Variable<String>(url);
    map['username'] = Variable<String>(username);
    map['password'] = Variable<String>(password);
    map['remote_folder'] = Variable<String>(remoteFolder);
    if (!nullToAbsent || inviteSecret != null) {
      map['invite_secret'] = Variable<String>(inviteSecret);
    }
    if (!nullToAbsent || lastTestOk != null) {
      map['last_test_ok'] = Variable<bool>(lastTestOk);
    }
    if (!nullToAbsent || lastTestMessage != null) {
      map['last_test_message'] = Variable<String>(lastTestMessage);
    }
    if (!nullToAbsent || lastTestedAt != null) {
      map['last_tested_at'] = Variable<int>(lastTestedAt);
    }
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  ProjectWebDavConfigsCompanion toCompanion(bool nullToAbsent) {
    return ProjectWebDavConfigsCompanion(
      projectId: Value(projectId),
      preset: Value(preset),
      url: Value(url),
      username: Value(username),
      password: Value(password),
      remoteFolder: Value(remoteFolder),
      inviteSecret: inviteSecret == null && nullToAbsent
          ? const Value.absent()
          : Value(inviteSecret),
      lastTestOk: lastTestOk == null && nullToAbsent
          ? const Value.absent()
          : Value(lastTestOk),
      lastTestMessage: lastTestMessage == null && nullToAbsent
          ? const Value.absent()
          : Value(lastTestMessage),
      lastTestedAt: lastTestedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastTestedAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory ProjectWebDavConfig.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ProjectWebDavConfig(
      projectId: serializer.fromJson<String>(json['projectId']),
      preset: serializer.fromJson<String>(json['preset']),
      url: serializer.fromJson<String>(json['url']),
      username: serializer.fromJson<String>(json['username']),
      password: serializer.fromJson<String>(json['password']),
      remoteFolder: serializer.fromJson<String>(json['remoteFolder']),
      inviteSecret: serializer.fromJson<String?>(json['inviteSecret']),
      lastTestOk: serializer.fromJson<bool?>(json['lastTestOk']),
      lastTestMessage: serializer.fromJson<String?>(json['lastTestMessage']),
      lastTestedAt: serializer.fromJson<int?>(json['lastTestedAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'projectId': serializer.toJson<String>(projectId),
      'preset': serializer.toJson<String>(preset),
      'url': serializer.toJson<String>(url),
      'username': serializer.toJson<String>(username),
      'password': serializer.toJson<String>(password),
      'remoteFolder': serializer.toJson<String>(remoteFolder),
      'inviteSecret': serializer.toJson<String?>(inviteSecret),
      'lastTestOk': serializer.toJson<bool?>(lastTestOk),
      'lastTestMessage': serializer.toJson<String?>(lastTestMessage),
      'lastTestedAt': serializer.toJson<int?>(lastTestedAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  ProjectWebDavConfig copyWith({
    String? projectId,
    String? preset,
    String? url,
    String? username,
    String? password,
    String? remoteFolder,
    Value<String?> inviteSecret = const Value.absent(),
    Value<bool?> lastTestOk = const Value.absent(),
    Value<String?> lastTestMessage = const Value.absent(),
    Value<int?> lastTestedAt = const Value.absent(),
    int? updatedAt,
  }) => ProjectWebDavConfig(
    projectId: projectId ?? this.projectId,
    preset: preset ?? this.preset,
    url: url ?? this.url,
    username: username ?? this.username,
    password: password ?? this.password,
    remoteFolder: remoteFolder ?? this.remoteFolder,
    inviteSecret: inviteSecret.present ? inviteSecret.value : this.inviteSecret,
    lastTestOk: lastTestOk.present ? lastTestOk.value : this.lastTestOk,
    lastTestMessage: lastTestMessage.present
        ? lastTestMessage.value
        : this.lastTestMessage,
    lastTestedAt: lastTestedAt.present ? lastTestedAt.value : this.lastTestedAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  ProjectWebDavConfig copyWithCompanion(ProjectWebDavConfigsCompanion data) {
    return ProjectWebDavConfig(
      projectId: data.projectId.present ? data.projectId.value : this.projectId,
      preset: data.preset.present ? data.preset.value : this.preset,
      url: data.url.present ? data.url.value : this.url,
      username: data.username.present ? data.username.value : this.username,
      password: data.password.present ? data.password.value : this.password,
      remoteFolder: data.remoteFolder.present
          ? data.remoteFolder.value
          : this.remoteFolder,
      inviteSecret: data.inviteSecret.present
          ? data.inviteSecret.value
          : this.inviteSecret,
      lastTestOk: data.lastTestOk.present
          ? data.lastTestOk.value
          : this.lastTestOk,
      lastTestMessage: data.lastTestMessage.present
          ? data.lastTestMessage.value
          : this.lastTestMessage,
      lastTestedAt: data.lastTestedAt.present
          ? data.lastTestedAt.value
          : this.lastTestedAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ProjectWebDavConfig(')
          ..write('projectId: $projectId, ')
          ..write('preset: $preset, ')
          ..write('url: $url, ')
          ..write('username: $username, ')
          ..write('password: $password, ')
          ..write('remoteFolder: $remoteFolder, ')
          ..write('inviteSecret: $inviteSecret, ')
          ..write('lastTestOk: $lastTestOk, ')
          ..write('lastTestMessage: $lastTestMessage, ')
          ..write('lastTestedAt: $lastTestedAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    projectId,
    preset,
    url,
    username,
    password,
    remoteFolder,
    inviteSecret,
    lastTestOk,
    lastTestMessage,
    lastTestedAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ProjectWebDavConfig &&
          other.projectId == this.projectId &&
          other.preset == this.preset &&
          other.url == this.url &&
          other.username == this.username &&
          other.password == this.password &&
          other.remoteFolder == this.remoteFolder &&
          other.inviteSecret == this.inviteSecret &&
          other.lastTestOk == this.lastTestOk &&
          other.lastTestMessage == this.lastTestMessage &&
          other.lastTestedAt == this.lastTestedAt &&
          other.updatedAt == this.updatedAt);
}

class ProjectWebDavConfigsCompanion
    extends UpdateCompanion<ProjectWebDavConfig> {
  final Value<String> projectId;
  final Value<String> preset;
  final Value<String> url;
  final Value<String> username;
  final Value<String> password;
  final Value<String> remoteFolder;
  final Value<String?> inviteSecret;
  final Value<bool?> lastTestOk;
  final Value<String?> lastTestMessage;
  final Value<int?> lastTestedAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const ProjectWebDavConfigsCompanion({
    this.projectId = const Value.absent(),
    this.preset = const Value.absent(),
    this.url = const Value.absent(),
    this.username = const Value.absent(),
    this.password = const Value.absent(),
    this.remoteFolder = const Value.absent(),
    this.inviteSecret = const Value.absent(),
    this.lastTestOk = const Value.absent(),
    this.lastTestMessage = const Value.absent(),
    this.lastTestedAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ProjectWebDavConfigsCompanion.insert({
    required String projectId,
    this.preset = const Value.absent(),
    this.url = const Value.absent(),
    this.username = const Value.absent(),
    this.password = const Value.absent(),
    required String remoteFolder,
    this.inviteSecret = const Value.absent(),
    this.lastTestOk = const Value.absent(),
    this.lastTestMessage = const Value.absent(),
    this.lastTestedAt = const Value.absent(),
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : projectId = Value(projectId),
       remoteFolder = Value(remoteFolder),
       updatedAt = Value(updatedAt);
  static Insertable<ProjectWebDavConfig> custom({
    Expression<String>? projectId,
    Expression<String>? preset,
    Expression<String>? url,
    Expression<String>? username,
    Expression<String>? password,
    Expression<String>? remoteFolder,
    Expression<String>? inviteSecret,
    Expression<bool>? lastTestOk,
    Expression<String>? lastTestMessage,
    Expression<int>? lastTestedAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (projectId != null) 'project_id': projectId,
      if (preset != null) 'preset': preset,
      if (url != null) 'url': url,
      if (username != null) 'username': username,
      if (password != null) 'password': password,
      if (remoteFolder != null) 'remote_folder': remoteFolder,
      if (inviteSecret != null) 'invite_secret': inviteSecret,
      if (lastTestOk != null) 'last_test_ok': lastTestOk,
      if (lastTestMessage != null) 'last_test_message': lastTestMessage,
      if (lastTestedAt != null) 'last_tested_at': lastTestedAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ProjectWebDavConfigsCompanion copyWith({
    Value<String>? projectId,
    Value<String>? preset,
    Value<String>? url,
    Value<String>? username,
    Value<String>? password,
    Value<String>? remoteFolder,
    Value<String?>? inviteSecret,
    Value<bool?>? lastTestOk,
    Value<String?>? lastTestMessage,
    Value<int?>? lastTestedAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return ProjectWebDavConfigsCompanion(
      projectId: projectId ?? this.projectId,
      preset: preset ?? this.preset,
      url: url ?? this.url,
      username: username ?? this.username,
      password: password ?? this.password,
      remoteFolder: remoteFolder ?? this.remoteFolder,
      inviteSecret: inviteSecret ?? this.inviteSecret,
      lastTestOk: lastTestOk ?? this.lastTestOk,
      lastTestMessage: lastTestMessage ?? this.lastTestMessage,
      lastTestedAt: lastTestedAt ?? this.lastTestedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (projectId.present) {
      map['project_id'] = Variable<String>(projectId.value);
    }
    if (preset.present) {
      map['preset'] = Variable<String>(preset.value);
    }
    if (url.present) {
      map['url'] = Variable<String>(url.value);
    }
    if (username.present) {
      map['username'] = Variable<String>(username.value);
    }
    if (password.present) {
      map['password'] = Variable<String>(password.value);
    }
    if (remoteFolder.present) {
      map['remote_folder'] = Variable<String>(remoteFolder.value);
    }
    if (inviteSecret.present) {
      map['invite_secret'] = Variable<String>(inviteSecret.value);
    }
    if (lastTestOk.present) {
      map['last_test_ok'] = Variable<bool>(lastTestOk.value);
    }
    if (lastTestMessage.present) {
      map['last_test_message'] = Variable<String>(lastTestMessage.value);
    }
    if (lastTestedAt.present) {
      map['last_tested_at'] = Variable<int>(lastTestedAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProjectWebDavConfigsCompanion(')
          ..write('projectId: $projectId, ')
          ..write('preset: $preset, ')
          ..write('url: $url, ')
          ..write('username: $username, ')
          ..write('password: $password, ')
          ..write('remoteFolder: $remoteFolder, ')
          ..write('inviteSecret: $inviteSecret, ')
          ..write('lastTestOk: $lastTestOk, ')
          ..write('lastTestMessage: $lastTestMessage, ')
          ..write('lastTestedAt: $lastTestedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ActivityLogsTable extends ActivityLogs
    with TableInfo<$ActivityLogsTable, ActivityLog> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ActivityLogsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _scopeProjectIdMeta = const VerificationMeta(
    'scopeProjectId',
  );
  @override
  late final GeneratedColumn<String> scopeProjectId = GeneratedColumn<String>(
    'scope_project_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _scopeAreaIdMeta = const VerificationMeta(
    'scopeAreaId',
  );
  @override
  late final GeneratedColumn<String> scopeAreaId = GeneratedColumn<String>(
    'scope_area_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _taskIdMeta = const VerificationMeta('taskId');
  @override
  late final GeneratedColumn<String> taskId = GeneratedColumn<String>(
    'task_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _taskTitleMeta = const VerificationMeta(
    'taskTitle',
  );
  @override
  late final GeneratedColumn<String> taskTitle = GeneratedColumn<String>(
    'task_title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _actorMemberIdMeta = const VerificationMeta(
    'actorMemberId',
  );
  @override
  late final GeneratedColumn<String> actorMemberId = GeneratedColumn<String>(
    'actor_member_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _actorNicknameMeta = const VerificationMeta(
    'actorNickname',
  );
  @override
  late final GeneratedColumn<String> actorNickname = GeneratedColumn<String>(
    'actor_nickname',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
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
  static const VerificationMeta _summaryRuMeta = const VerificationMeta(
    'summaryRu',
  );
  @override
  late final GeneratedColumn<String> summaryRu = GeneratedColumn<String>(
    'summary_ru',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _diffJsonMeta = const VerificationMeta(
    'diffJson',
  );
  @override
  late final GeneratedColumn<String> diffJson = GeneratedColumn<String>(
    'diff_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _occurredAtMeta = const VerificationMeta(
    'occurredAt',
  );
  @override
  late final GeneratedColumn<int> occurredAt = GeneratedColumn<int>(
    'occurred_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _logicalChangeIdMeta = const VerificationMeta(
    'logicalChangeId',
  );
  @override
  late final GeneratedColumn<String> logicalChangeId = GeneratedColumn<String>(
    'logical_change_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    scopeProjectId,
    scopeAreaId,
    taskId,
    taskTitle,
    actorMemberId,
    actorNickname,
    actionType,
    summaryRu,
    diffJson,
    occurredAt,
    logicalChangeId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'activity_logs';
  @override
  VerificationContext validateIntegrity(
    Insertable<ActivityLog> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('scope_project_id')) {
      context.handle(
        _scopeProjectIdMeta,
        scopeProjectId.isAcceptableOrUnknown(
          data['scope_project_id']!,
          _scopeProjectIdMeta,
        ),
      );
    }
    if (data.containsKey('scope_area_id')) {
      context.handle(
        _scopeAreaIdMeta,
        scopeAreaId.isAcceptableOrUnknown(
          data['scope_area_id']!,
          _scopeAreaIdMeta,
        ),
      );
    }
    if (data.containsKey('task_id')) {
      context.handle(
        _taskIdMeta,
        taskId.isAcceptableOrUnknown(data['task_id']!, _taskIdMeta),
      );
    } else if (isInserting) {
      context.missing(_taskIdMeta);
    }
    if (data.containsKey('task_title')) {
      context.handle(
        _taskTitleMeta,
        taskTitle.isAcceptableOrUnknown(data['task_title']!, _taskTitleMeta),
      );
    } else if (isInserting) {
      context.missing(_taskTitleMeta);
    }
    if (data.containsKey('actor_member_id')) {
      context.handle(
        _actorMemberIdMeta,
        actorMemberId.isAcceptableOrUnknown(
          data['actor_member_id']!,
          _actorMemberIdMeta,
        ),
      );
    }
    if (data.containsKey('actor_nickname')) {
      context.handle(
        _actorNicknameMeta,
        actorNickname.isAcceptableOrUnknown(
          data['actor_nickname']!,
          _actorNicknameMeta,
        ),
      );
    }
    if (data.containsKey('action_type')) {
      context.handle(
        _actionTypeMeta,
        actionType.isAcceptableOrUnknown(data['action_type']!, _actionTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_actionTypeMeta);
    }
    if (data.containsKey('summary_ru')) {
      context.handle(
        _summaryRuMeta,
        summaryRu.isAcceptableOrUnknown(data['summary_ru']!, _summaryRuMeta),
      );
    } else if (isInserting) {
      context.missing(_summaryRuMeta);
    }
    if (data.containsKey('diff_json')) {
      context.handle(
        _diffJsonMeta,
        diffJson.isAcceptableOrUnknown(data['diff_json']!, _diffJsonMeta),
      );
    }
    if (data.containsKey('occurred_at')) {
      context.handle(
        _occurredAtMeta,
        occurredAt.isAcceptableOrUnknown(data['occurred_at']!, _occurredAtMeta),
      );
    } else if (isInserting) {
      context.missing(_occurredAtMeta);
    }
    if (data.containsKey('logical_change_id')) {
      context.handle(
        _logicalChangeIdMeta,
        logicalChangeId.isAcceptableOrUnknown(
          data['logical_change_id']!,
          _logicalChangeIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_logicalChangeIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ActivityLog map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ActivityLog(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      scopeProjectId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}scope_project_id'],
      ),
      scopeAreaId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}scope_area_id'],
      ),
      taskId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}task_id'],
      )!,
      taskTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}task_title'],
      )!,
      actorMemberId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}actor_member_id'],
      ),
      actorNickname: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}actor_nickname'],
      ),
      actionType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}action_type'],
      )!,
      summaryRu: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}summary_ru'],
      )!,
      diffJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}diff_json'],
      ),
      occurredAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}occurred_at'],
      )!,
      logicalChangeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}logical_change_id'],
      )!,
    );
  }

  @override
  $ActivityLogsTable createAlias(String alias) {
    return $ActivityLogsTable(attachedDatabase, alias);
  }
}

class ActivityLog extends DataClass implements Insertable<ActivityLog> {
  final String id;
  final String? scopeProjectId;
  final String? scopeAreaId;
  final String taskId;
  final String taskTitle;
  final String? actorMemberId;
  final String? actorNickname;

  /// One of: `'created'`, `'completed'`, `'updated'`, `'deleted'`.
  final String actionType;
  final String summaryRu;
  final String? diffJson;
  final int occurredAt;
  final String logicalChangeId;
  const ActivityLog({
    required this.id,
    this.scopeProjectId,
    this.scopeAreaId,
    required this.taskId,
    required this.taskTitle,
    this.actorMemberId,
    this.actorNickname,
    required this.actionType,
    required this.summaryRu,
    this.diffJson,
    required this.occurredAt,
    required this.logicalChangeId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || scopeProjectId != null) {
      map['scope_project_id'] = Variable<String>(scopeProjectId);
    }
    if (!nullToAbsent || scopeAreaId != null) {
      map['scope_area_id'] = Variable<String>(scopeAreaId);
    }
    map['task_id'] = Variable<String>(taskId);
    map['task_title'] = Variable<String>(taskTitle);
    if (!nullToAbsent || actorMemberId != null) {
      map['actor_member_id'] = Variable<String>(actorMemberId);
    }
    if (!nullToAbsent || actorNickname != null) {
      map['actor_nickname'] = Variable<String>(actorNickname);
    }
    map['action_type'] = Variable<String>(actionType);
    map['summary_ru'] = Variable<String>(summaryRu);
    if (!nullToAbsent || diffJson != null) {
      map['diff_json'] = Variable<String>(diffJson);
    }
    map['occurred_at'] = Variable<int>(occurredAt);
    map['logical_change_id'] = Variable<String>(logicalChangeId);
    return map;
  }

  ActivityLogsCompanion toCompanion(bool nullToAbsent) {
    return ActivityLogsCompanion(
      id: Value(id),
      scopeProjectId: scopeProjectId == null && nullToAbsent
          ? const Value.absent()
          : Value(scopeProjectId),
      scopeAreaId: scopeAreaId == null && nullToAbsent
          ? const Value.absent()
          : Value(scopeAreaId),
      taskId: Value(taskId),
      taskTitle: Value(taskTitle),
      actorMemberId: actorMemberId == null && nullToAbsent
          ? const Value.absent()
          : Value(actorMemberId),
      actorNickname: actorNickname == null && nullToAbsent
          ? const Value.absent()
          : Value(actorNickname),
      actionType: Value(actionType),
      summaryRu: Value(summaryRu),
      diffJson: diffJson == null && nullToAbsent
          ? const Value.absent()
          : Value(diffJson),
      occurredAt: Value(occurredAt),
      logicalChangeId: Value(logicalChangeId),
    );
  }

  factory ActivityLog.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ActivityLog(
      id: serializer.fromJson<String>(json['id']),
      scopeProjectId: serializer.fromJson<String?>(json['scopeProjectId']),
      scopeAreaId: serializer.fromJson<String?>(json['scopeAreaId']),
      taskId: serializer.fromJson<String>(json['taskId']),
      taskTitle: serializer.fromJson<String>(json['taskTitle']),
      actorMemberId: serializer.fromJson<String?>(json['actorMemberId']),
      actorNickname: serializer.fromJson<String?>(json['actorNickname']),
      actionType: serializer.fromJson<String>(json['actionType']),
      summaryRu: serializer.fromJson<String>(json['summaryRu']),
      diffJson: serializer.fromJson<String?>(json['diffJson']),
      occurredAt: serializer.fromJson<int>(json['occurredAt']),
      logicalChangeId: serializer.fromJson<String>(json['logicalChangeId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'scopeProjectId': serializer.toJson<String?>(scopeProjectId),
      'scopeAreaId': serializer.toJson<String?>(scopeAreaId),
      'taskId': serializer.toJson<String>(taskId),
      'taskTitle': serializer.toJson<String>(taskTitle),
      'actorMemberId': serializer.toJson<String?>(actorMemberId),
      'actorNickname': serializer.toJson<String?>(actorNickname),
      'actionType': serializer.toJson<String>(actionType),
      'summaryRu': serializer.toJson<String>(summaryRu),
      'diffJson': serializer.toJson<String?>(diffJson),
      'occurredAt': serializer.toJson<int>(occurredAt),
      'logicalChangeId': serializer.toJson<String>(logicalChangeId),
    };
  }

  ActivityLog copyWith({
    String? id,
    Value<String?> scopeProjectId = const Value.absent(),
    Value<String?> scopeAreaId = const Value.absent(),
    String? taskId,
    String? taskTitle,
    Value<String?> actorMemberId = const Value.absent(),
    Value<String?> actorNickname = const Value.absent(),
    String? actionType,
    String? summaryRu,
    Value<String?> diffJson = const Value.absent(),
    int? occurredAt,
    String? logicalChangeId,
  }) => ActivityLog(
    id: id ?? this.id,
    scopeProjectId: scopeProjectId.present
        ? scopeProjectId.value
        : this.scopeProjectId,
    scopeAreaId: scopeAreaId.present ? scopeAreaId.value : this.scopeAreaId,
    taskId: taskId ?? this.taskId,
    taskTitle: taskTitle ?? this.taskTitle,
    actorMemberId: actorMemberId.present
        ? actorMemberId.value
        : this.actorMemberId,
    actorNickname: actorNickname.present
        ? actorNickname.value
        : this.actorNickname,
    actionType: actionType ?? this.actionType,
    summaryRu: summaryRu ?? this.summaryRu,
    diffJson: diffJson.present ? diffJson.value : this.diffJson,
    occurredAt: occurredAt ?? this.occurredAt,
    logicalChangeId: logicalChangeId ?? this.logicalChangeId,
  );
  ActivityLog copyWithCompanion(ActivityLogsCompanion data) {
    return ActivityLog(
      id: data.id.present ? data.id.value : this.id,
      scopeProjectId: data.scopeProjectId.present
          ? data.scopeProjectId.value
          : this.scopeProjectId,
      scopeAreaId: data.scopeAreaId.present
          ? data.scopeAreaId.value
          : this.scopeAreaId,
      taskId: data.taskId.present ? data.taskId.value : this.taskId,
      taskTitle: data.taskTitle.present ? data.taskTitle.value : this.taskTitle,
      actorMemberId: data.actorMemberId.present
          ? data.actorMemberId.value
          : this.actorMemberId,
      actorNickname: data.actorNickname.present
          ? data.actorNickname.value
          : this.actorNickname,
      actionType: data.actionType.present
          ? data.actionType.value
          : this.actionType,
      summaryRu: data.summaryRu.present ? data.summaryRu.value : this.summaryRu,
      diffJson: data.diffJson.present ? data.diffJson.value : this.diffJson,
      occurredAt: data.occurredAt.present
          ? data.occurredAt.value
          : this.occurredAt,
      logicalChangeId: data.logicalChangeId.present
          ? data.logicalChangeId.value
          : this.logicalChangeId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ActivityLog(')
          ..write('id: $id, ')
          ..write('scopeProjectId: $scopeProjectId, ')
          ..write('scopeAreaId: $scopeAreaId, ')
          ..write('taskId: $taskId, ')
          ..write('taskTitle: $taskTitle, ')
          ..write('actorMemberId: $actorMemberId, ')
          ..write('actorNickname: $actorNickname, ')
          ..write('actionType: $actionType, ')
          ..write('summaryRu: $summaryRu, ')
          ..write('diffJson: $diffJson, ')
          ..write('occurredAt: $occurredAt, ')
          ..write('logicalChangeId: $logicalChangeId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    scopeProjectId,
    scopeAreaId,
    taskId,
    taskTitle,
    actorMemberId,
    actorNickname,
    actionType,
    summaryRu,
    diffJson,
    occurredAt,
    logicalChangeId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ActivityLog &&
          other.id == this.id &&
          other.scopeProjectId == this.scopeProjectId &&
          other.scopeAreaId == this.scopeAreaId &&
          other.taskId == this.taskId &&
          other.taskTitle == this.taskTitle &&
          other.actorMemberId == this.actorMemberId &&
          other.actorNickname == this.actorNickname &&
          other.actionType == this.actionType &&
          other.summaryRu == this.summaryRu &&
          other.diffJson == this.diffJson &&
          other.occurredAt == this.occurredAt &&
          other.logicalChangeId == this.logicalChangeId);
}

class ActivityLogsCompanion extends UpdateCompanion<ActivityLog> {
  final Value<String> id;
  final Value<String?> scopeProjectId;
  final Value<String?> scopeAreaId;
  final Value<String> taskId;
  final Value<String> taskTitle;
  final Value<String?> actorMemberId;
  final Value<String?> actorNickname;
  final Value<String> actionType;
  final Value<String> summaryRu;
  final Value<String?> diffJson;
  final Value<int> occurredAt;
  final Value<String> logicalChangeId;
  final Value<int> rowid;
  const ActivityLogsCompanion({
    this.id = const Value.absent(),
    this.scopeProjectId = const Value.absent(),
    this.scopeAreaId = const Value.absent(),
    this.taskId = const Value.absent(),
    this.taskTitle = const Value.absent(),
    this.actorMemberId = const Value.absent(),
    this.actorNickname = const Value.absent(),
    this.actionType = const Value.absent(),
    this.summaryRu = const Value.absent(),
    this.diffJson = const Value.absent(),
    this.occurredAt = const Value.absent(),
    this.logicalChangeId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ActivityLogsCompanion.insert({
    required String id,
    this.scopeProjectId = const Value.absent(),
    this.scopeAreaId = const Value.absent(),
    required String taskId,
    required String taskTitle,
    this.actorMemberId = const Value.absent(),
    this.actorNickname = const Value.absent(),
    required String actionType,
    required String summaryRu,
    this.diffJson = const Value.absent(),
    required int occurredAt,
    required String logicalChangeId,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       taskId = Value(taskId),
       taskTitle = Value(taskTitle),
       actionType = Value(actionType),
       summaryRu = Value(summaryRu),
       occurredAt = Value(occurredAt),
       logicalChangeId = Value(logicalChangeId);
  static Insertable<ActivityLog> custom({
    Expression<String>? id,
    Expression<String>? scopeProjectId,
    Expression<String>? scopeAreaId,
    Expression<String>? taskId,
    Expression<String>? taskTitle,
    Expression<String>? actorMemberId,
    Expression<String>? actorNickname,
    Expression<String>? actionType,
    Expression<String>? summaryRu,
    Expression<String>? diffJson,
    Expression<int>? occurredAt,
    Expression<String>? logicalChangeId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (scopeProjectId != null) 'scope_project_id': scopeProjectId,
      if (scopeAreaId != null) 'scope_area_id': scopeAreaId,
      if (taskId != null) 'task_id': taskId,
      if (taskTitle != null) 'task_title': taskTitle,
      if (actorMemberId != null) 'actor_member_id': actorMemberId,
      if (actorNickname != null) 'actor_nickname': actorNickname,
      if (actionType != null) 'action_type': actionType,
      if (summaryRu != null) 'summary_ru': summaryRu,
      if (diffJson != null) 'diff_json': diffJson,
      if (occurredAt != null) 'occurred_at': occurredAt,
      if (logicalChangeId != null) 'logical_change_id': logicalChangeId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ActivityLogsCompanion copyWith({
    Value<String>? id,
    Value<String?>? scopeProjectId,
    Value<String?>? scopeAreaId,
    Value<String>? taskId,
    Value<String>? taskTitle,
    Value<String?>? actorMemberId,
    Value<String?>? actorNickname,
    Value<String>? actionType,
    Value<String>? summaryRu,
    Value<String?>? diffJson,
    Value<int>? occurredAt,
    Value<String>? logicalChangeId,
    Value<int>? rowid,
  }) {
    return ActivityLogsCompanion(
      id: id ?? this.id,
      scopeProjectId: scopeProjectId ?? this.scopeProjectId,
      scopeAreaId: scopeAreaId ?? this.scopeAreaId,
      taskId: taskId ?? this.taskId,
      taskTitle: taskTitle ?? this.taskTitle,
      actorMemberId: actorMemberId ?? this.actorMemberId,
      actorNickname: actorNickname ?? this.actorNickname,
      actionType: actionType ?? this.actionType,
      summaryRu: summaryRu ?? this.summaryRu,
      diffJson: diffJson ?? this.diffJson,
      occurredAt: occurredAt ?? this.occurredAt,
      logicalChangeId: logicalChangeId ?? this.logicalChangeId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (scopeProjectId.present) {
      map['scope_project_id'] = Variable<String>(scopeProjectId.value);
    }
    if (scopeAreaId.present) {
      map['scope_area_id'] = Variable<String>(scopeAreaId.value);
    }
    if (taskId.present) {
      map['task_id'] = Variable<String>(taskId.value);
    }
    if (taskTitle.present) {
      map['task_title'] = Variable<String>(taskTitle.value);
    }
    if (actorMemberId.present) {
      map['actor_member_id'] = Variable<String>(actorMemberId.value);
    }
    if (actorNickname.present) {
      map['actor_nickname'] = Variable<String>(actorNickname.value);
    }
    if (actionType.present) {
      map['action_type'] = Variable<String>(actionType.value);
    }
    if (summaryRu.present) {
      map['summary_ru'] = Variable<String>(summaryRu.value);
    }
    if (diffJson.present) {
      map['diff_json'] = Variable<String>(diffJson.value);
    }
    if (occurredAt.present) {
      map['occurred_at'] = Variable<int>(occurredAt.value);
    }
    if (logicalChangeId.present) {
      map['logical_change_id'] = Variable<String>(logicalChangeId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ActivityLogsCompanion(')
          ..write('id: $id, ')
          ..write('scopeProjectId: $scopeProjectId, ')
          ..write('scopeAreaId: $scopeAreaId, ')
          ..write('taskId: $taskId, ')
          ..write('taskTitle: $taskTitle, ')
          ..write('actorMemberId: $actorMemberId, ')
          ..write('actorNickname: $actorNickname, ')
          ..write('actionType: $actionType, ')
          ..write('summaryRu: $summaryRu, ')
          ..write('diffJson: $diffJson, ')
          ..write('occurredAt: $occurredAt, ')
          ..write('logicalChangeId: $logicalChangeId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalPrefsTable extends LocalPrefs
    with TableInfo<$LocalPrefsTable, LocalPref> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalPrefsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueJsonMeta = const VerificationMeta(
    'valueJson',
  );
  @override
  late final GeneratedColumn<String> valueJson = GeneratedColumn<String>(
    'value_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, valueJson, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_prefs';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalPref> instance, {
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
    if (data.containsKey('value_json')) {
      context.handle(
        _valueJsonMeta,
        valueJson.isAcceptableOrUnknown(data['value_json']!, _valueJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_valueJsonMeta);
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
  LocalPref map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalPref(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      valueJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value_json'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $LocalPrefsTable createAlias(String alias) {
    return $LocalPrefsTable(attachedDatabase, alias);
  }
}

class LocalPref extends DataClass implements Insertable<LocalPref> {
  final String key;
  final String valueJson;
  final int updatedAt;
  const LocalPref({
    required this.key,
    required this.valueJson,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value_json'] = Variable<String>(valueJson);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  LocalPrefsCompanion toCompanion(bool nullToAbsent) {
    return LocalPrefsCompanion(
      key: Value(key),
      valueJson: Value(valueJson),
      updatedAt: Value(updatedAt),
    );
  }

  factory LocalPref.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalPref(
      key: serializer.fromJson<String>(json['key']),
      valueJson: serializer.fromJson<String>(json['valueJson']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'valueJson': serializer.toJson<String>(valueJson),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  LocalPref copyWith({String? key, String? valueJson, int? updatedAt}) =>
      LocalPref(
        key: key ?? this.key,
        valueJson: valueJson ?? this.valueJson,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  LocalPref copyWithCompanion(LocalPrefsCompanion data) {
    return LocalPref(
      key: data.key.present ? data.key.value : this.key,
      valueJson: data.valueJson.present ? data.valueJson.value : this.valueJson,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalPref(')
          ..write('key: $key, ')
          ..write('valueJson: $valueJson, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, valueJson, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalPref &&
          other.key == this.key &&
          other.valueJson == this.valueJson &&
          other.updatedAt == this.updatedAt);
}

class LocalPrefsCompanion extends UpdateCompanion<LocalPref> {
  final Value<String> key;
  final Value<String> valueJson;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const LocalPrefsCompanion({
    this.key = const Value.absent(),
    this.valueJson = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalPrefsCompanion.insert({
    required String key,
    required String valueJson,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       valueJson = Value(valueJson),
       updatedAt = Value(updatedAt);
  static Insertable<LocalPref> custom({
    Expression<String>? key,
    Expression<String>? valueJson,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (valueJson != null) 'value_json': valueJson,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalPrefsCompanion copyWith({
    Value<String>? key,
    Value<String>? valueJson,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return LocalPrefsCompanion(
      key: key ?? this.key,
      valueJson: valueJson ?? this.valueJson,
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
    if (valueJson.present) {
      map['value_json'] = Variable<String>(valueJson.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalPrefsCompanion(')
          ..write('key: $key, ')
          ..write('valueJson: $valueJson, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $AreasTable areas = $AreasTable(this);
  late final $TagsTable tags = $TagsTable(this);
  late final $EntityLinksTable entityLinks = $EntityLinksTable(this);
  late final $AppSettingsTable appSettings = $AppSettingsTable(this);
  late final $ProjectsTable projects = $ProjectsTable(this);
  late final $SectionsTable sections = $SectionsTable(this);
  late final $TasksTable tasks = $TasksTable(this);
  late final $SubtasksTable subtasks = $SubtasksTable(this);
  late final $TaskTagsTable taskTags = $TaskTagsTable(this);
  late final $SavedFiltersTable savedFilters = $SavedFiltersTable(this);
  late final $HabitsTable habits = $HabitsTable(this);
  late final $HabitLogsTable habitLogs = $HabitLogsTable(this);
  late final $GoalsTable goals = $GoalsTable(this);
  late final $ReviewsTable reviews = $ReviewsTable(this);
  late final $HealthDailyLogsTable healthDailyLogs = $HealthDailyLogsTable(
    this,
  );
  late final $SyncCursorsTable syncCursors = $SyncCursorsTable(this);
  late final $AppliedEventsTable appliedEvents = $AppliedEventsTable(this);
  late final $FieldClocksTable fieldClocks = $FieldClocksTable(this);
  late final $ProjectMembersTable projectMembers = $ProjectMembersTable(this);
  late final $ProjectWebDavConfigsTable projectWebDavConfigs =
      $ProjectWebDavConfigsTable(this);
  late final $ActivityLogsTable activityLogs = $ActivityLogsTable(this);
  late final $LocalPrefsTable localPrefs = $LocalPrefsTable(this);
  late final Index idxEntityLinksSource = Index(
    'idx_entity_links_source',
    'CREATE INDEX idx_entity_links_source ON entity_links (source_type, source_id)',
  );
  late final Index idxEntityLinksTarget = Index(
    'idx_entity_links_target',
    'CREATE INDEX idx_entity_links_target ON entity_links (target_type, target_id)',
  );
  late final Index idxSectionsProject = Index(
    'idx_sections_project',
    'CREATE INDEX idx_sections_project ON sections (project_id)',
  );
  late final Index idxTasksStatusDeleted = Index(
    'idx_tasks_status_deleted',
    'CREATE INDEX idx_tasks_status_deleted ON tasks (status, deleted_at)',
  );
  late final Index idxTasksScheduledDate = Index(
    'idx_tasks_scheduled_date',
    'CREATE INDEX idx_tasks_scheduled_date ON tasks (scheduled_date)',
  );
  late final Index idxTasksDeadline = Index(
    'idx_tasks_deadline',
    'CREATE INDEX idx_tasks_deadline ON tasks (deadline)',
  );
  late final Index idxTasksProjectSection = Index(
    'idx_tasks_project_section',
    'CREATE INDEX idx_tasks_project_section ON tasks (project_id, section_id)',
  );
  late final Index idxSubtasksTask = Index(
    'idx_subtasks_task',
    'CREATE INDEX idx_subtasks_task ON subtasks (task_id)',
  );
  late final Index idxHabitLogsHabitDate = Index(
    'idx_habit_logs_habit_date',
    'CREATE INDEX idx_habit_logs_habit_date ON habit_logs (habit_id, date_key)',
  );
  late final Index idxHabitLogsDateKey = Index(
    'idx_habit_logs_date_key',
    'CREATE INDEX idx_habit_logs_date_key ON habit_logs (date_key)',
  );
  late final Index idxGoalsStatusDeleted = Index(
    'idx_goals_status_deleted',
    'CREATE INDEX idx_goals_status_deleted ON goals (status, deleted_at)',
  );
  late final Index idxGoalsArea = Index(
    'idx_goals_area',
    'CREATE INDEX idx_goals_area ON goals (area_id)',
  );
  late final Index idxReviewsTypePeriod = Index(
    'idx_reviews_type_period',
    'CREATE INDEX idx_reviews_type_period ON reviews (review_type, period_key)',
  );
  late final Index idxProjectMembersProject = Index(
    'idx_project_members_project',
    'CREATE INDEX idx_project_members_project ON project_members (project_id)',
  );
  late final Index idxActivityLogsProjectTime = Index(
    'idx_activity_logs_project_time',
    'CREATE INDEX idx_activity_logs_project_time ON activity_logs (scope_project_id, occurred_at)',
  );
  late final Index idxActivityLogsAreaTime = Index(
    'idx_activity_logs_area_time',
    'CREATE INDEX idx_activity_logs_area_time ON activity_logs (scope_area_id, occurred_at)',
  );
  late final Index idxActivityLogsTask = Index(
    'idx_activity_logs_task',
    'CREATE INDEX idx_activity_logs_task ON activity_logs (task_id)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    areas,
    tags,
    entityLinks,
    appSettings,
    projects,
    sections,
    tasks,
    subtasks,
    taskTags,
    savedFilters,
    habits,
    habitLogs,
    goals,
    reviews,
    healthDailyLogs,
    syncCursors,
    appliedEvents,
    fieldClocks,
    projectMembers,
    projectWebDavConfigs,
    activityLogs,
    localPrefs,
    idxEntityLinksSource,
    idxEntityLinksTarget,
    idxSectionsProject,
    idxTasksStatusDeleted,
    idxTasksScheduledDate,
    idxTasksDeadline,
    idxTasksProjectSection,
    idxSubtasksTask,
    idxHabitLogsHabitDate,
    idxHabitLogsDateKey,
    idxGoalsStatusDeleted,
    idxGoalsArea,
    idxReviewsTypePeriod,
    idxProjectMembersProject,
    idxActivityLogsProjectTime,
    idxActivityLogsAreaTime,
    idxActivityLogsTask,
  ];
}

typedef $$AreasTableCreateCompanionBuilder = AreasCompanion Function({
  required String id,
  required String name,
  Value<String> icon,
  Value<String> colorToken,
  required String sortOrder,
  Value<bool> isArchived,
  required int createdAt,
  required int updatedAt,
  Value<int?> deletedAt,
  Value<int> rowid,
});
typedef $$AreasTableUpdateCompanionBuilder = AreasCompanion Function({
  Value<String> id,
  Value<String> name,
  Value<String> icon,
  Value<String> colorToken,
  Value<String> sortOrder,
  Value<bool> isArchived,
  Value<int> createdAt,
  Value<int> updatedAt,
  Value<int?> deletedAt,
  Value<int> rowid,
});

class $$AreasTableFilterComposer extends Composer<_$AppDatabase, $AreasTable> {
  $$AreasTableFilterComposer({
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

  ColumnFilters<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get colorToken => $composableBuilder(
    column: $table.colorToken,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isArchived => $composableBuilder(
    column: $table.isArchived,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AreasTableOrderingComposer
    extends Composer<_$AppDatabase, $AreasTable> {
  $$AreasTableOrderingComposer({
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

  ColumnOrderings<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get colorToken => $composableBuilder(
    column: $table.colorToken,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isArchived => $composableBuilder(
    column: $table.isArchived,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AreasTableAnnotationComposer
    extends Composer<_$AppDatabase, $AreasTable> {
  $$AreasTableAnnotationComposer({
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

  GeneratedColumn<String> get icon =>
      $composableBuilder(column: $table.icon, builder: (column) => column);

  GeneratedColumn<String> get colorToken => $composableBuilder(
    column: $table.colorToken,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<bool> get isArchived => $composableBuilder(
    column: $table.isArchived,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);
}

class $$AreasTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AreasTable,
          Area,
          $$AreasTableFilterComposer,
          $$AreasTableOrderingComposer,
          $$AreasTableAnnotationComposer,
          $$AreasTableCreateCompanionBuilder,
          $$AreasTableUpdateCompanionBuilder,
          (Area, BaseReferences<_$AppDatabase, $AreasTable, Area>),
          Area,
          PrefetchHooks Function()
        > {
  $$AreasTableTableManager(_$AppDatabase db, $AreasTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AreasTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AreasTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AreasTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> icon = const Value.absent(),
                Value<String> colorToken = const Value.absent(),
                Value<String> sortOrder = const Value.absent(),
                Value<bool> isArchived = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AreasCompanion(
                id: id,
                name: name,
                icon: icon,
                colorToken: colorToken,
                sortOrder: sortOrder,
                isArchived: isArchived,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                Value<String> icon = const Value.absent(),
                Value<String> colorToken = const Value.absent(),
                required String sortOrder,
                Value<bool> isArchived = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AreasCompanion.insert(
                id: id,
                name: name,
                icon: icon,
                colorToken: colorToken,
                sortOrder: sortOrder,
                isArchived: isArchived,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AreasTable, Area>(table),
                  BaseReferences<_$AppDatabase, $AreasTable, Area>(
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

typedef $$AreasTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AreasTable,
      Area,
      $$AreasTableFilterComposer,
      $$AreasTableOrderingComposer,
      $$AreasTableAnnotationComposer,
      $$AreasTableCreateCompanionBuilder,
      $$AreasTableUpdateCompanionBuilder,
      (Area, BaseReferences<_$AppDatabase, $AreasTable, Area>),
      Area,
      PrefetchHooks Function()
    >;
typedef $$TagsTableCreateCompanionBuilder = TagsCompanion Function({
  required String id,
  required String name,
  Value<String> colorToken,
  required int createdAt,
  Value<int?> deletedAt,
  Value<int> rowid,
});
typedef $$TagsTableUpdateCompanionBuilder = TagsCompanion Function({
  Value<String> id,
  Value<String> name,
  Value<String> colorToken,
  Value<int> createdAt,
  Value<int?> deletedAt,
  Value<int> rowid,
});

class $$TagsTableFilterComposer extends Composer<_$AppDatabase, $TagsTable> {
  $$TagsTableFilterComposer({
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

  ColumnFilters<String> get colorToken => $composableBuilder(
    column: $table.colorToken,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TagsTableOrderingComposer extends Composer<_$AppDatabase, $TagsTable> {
  $$TagsTableOrderingComposer({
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

  ColumnOrderings<String> get colorToken => $composableBuilder(
    column: $table.colorToken,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TagsTableAnnotationComposer
    extends Composer<_$AppDatabase, $TagsTable> {
  $$TagsTableAnnotationComposer({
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

  GeneratedColumn<String> get colorToken => $composableBuilder(
    column: $table.colorToken,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);
}

class $$TagsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TagsTable,
          Tag,
          $$TagsTableFilterComposer,
          $$TagsTableOrderingComposer,
          $$TagsTableAnnotationComposer,
          $$TagsTableCreateCompanionBuilder,
          $$TagsTableUpdateCompanionBuilder,
          (Tag, BaseReferences<_$AppDatabase, $TagsTable, Tag>),
          Tag,
          PrefetchHooks Function()
        > {
  $$TagsTableTableManager(_$AppDatabase db, $TagsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TagsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TagsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TagsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> colorToken = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TagsCompanion(
                id: id,
                name: name,
                colorToken: colorToken,
                createdAt: createdAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                Value<String> colorToken = const Value.absent(),
                required int createdAt,
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TagsCompanion.insert(
                id: id,
                name: name,
                colorToken: colorToken,
                createdAt: createdAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TagsTable, Tag>(table),
                  BaseReferences<_$AppDatabase, $TagsTable, Tag>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TagsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TagsTable,
      Tag,
      $$TagsTableFilterComposer,
      $$TagsTableOrderingComposer,
      $$TagsTableAnnotationComposer,
      $$TagsTableCreateCompanionBuilder,
      $$TagsTableUpdateCompanionBuilder,
      (Tag, BaseReferences<_$AppDatabase, $TagsTable, Tag>),
      Tag,
      PrefetchHooks Function()
    >;
typedef $$EntityLinksTableCreateCompanionBuilder =
    EntityLinksCompanion Function({
      required String id,
      required String sourceType,
      required String sourceId,
      required String targetType,
      required String targetId,
      required String relation,
      Value<double> weight,
      required int createdAt,
      Value<int?> deletedAt,
      Value<int> rowid,
    });
typedef $$EntityLinksTableUpdateCompanionBuilder =
    EntityLinksCompanion Function({
      Value<String> id,
      Value<String> sourceType,
      Value<String> sourceId,
      Value<String> targetType,
      Value<String> targetId,
      Value<String> relation,
      Value<double> weight,
      Value<int> createdAt,
      Value<int?> deletedAt,
      Value<int> rowid,
    });

class $$EntityLinksTableFilterComposer
    extends Composer<_$AppDatabase, $EntityLinksTable> {
  $$EntityLinksTableFilterComposer({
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

  ColumnFilters<String> get sourceType => $composableBuilder(
    column: $table.sourceType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get targetType => $composableBuilder(
    column: $table.targetType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get targetId => $composableBuilder(
    column: $table.targetId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get relation => $composableBuilder(
    column: $table.relation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get weight => $composableBuilder(
    column: $table.weight,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$EntityLinksTableOrderingComposer
    extends Composer<_$AppDatabase, $EntityLinksTable> {
  $$EntityLinksTableOrderingComposer({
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

  ColumnOrderings<String> get sourceType => $composableBuilder(
    column: $table.sourceType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get targetType => $composableBuilder(
    column: $table.targetType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get targetId => $composableBuilder(
    column: $table.targetId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get relation => $composableBuilder(
    column: $table.relation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get weight => $composableBuilder(
    column: $table.weight,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$EntityLinksTableAnnotationComposer
    extends Composer<_$AppDatabase, $EntityLinksTable> {
  $$EntityLinksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get sourceType => $composableBuilder(
    column: $table.sourceType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get targetType => $composableBuilder(
    column: $table.targetType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get targetId =>
      $composableBuilder(column: $table.targetId, builder: (column) => column);

  GeneratedColumn<String> get relation =>
      $composableBuilder(column: $table.relation, builder: (column) => column);

  GeneratedColumn<double> get weight =>
      $composableBuilder(column: $table.weight, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);
}

class $$EntityLinksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $EntityLinksTable,
          EntityLink,
          $$EntityLinksTableFilterComposer,
          $$EntityLinksTableOrderingComposer,
          $$EntityLinksTableAnnotationComposer,
          $$EntityLinksTableCreateCompanionBuilder,
          $$EntityLinksTableUpdateCompanionBuilder,
          (
            EntityLink,
            BaseReferences<_$AppDatabase, $EntityLinksTable, EntityLink>,
          ),
          EntityLink,
          PrefetchHooks Function()
        > {
  $$EntityLinksTableTableManager(_$AppDatabase db, $EntityLinksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$EntityLinksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$EntityLinksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$EntityLinksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> sourceType = const Value.absent(),
                Value<String> sourceId = const Value.absent(),
                Value<String> targetType = const Value.absent(),
                Value<String> targetId = const Value.absent(),
                Value<String> relation = const Value.absent(),
                Value<double> weight = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EntityLinksCompanion(
                id: id,
                sourceType: sourceType,
                sourceId: sourceId,
                targetType: targetType,
                targetId: targetId,
                relation: relation,
                weight: weight,
                createdAt: createdAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String sourceType,
                required String sourceId,
                required String targetType,
                required String targetId,
                required String relation,
                Value<double> weight = const Value.absent(),
                required int createdAt,
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EntityLinksCompanion.insert(
                id: id,
                sourceType: sourceType,
                sourceId: sourceId,
                targetType: targetType,
                targetId: targetId,
                relation: relation,
                weight: weight,
                createdAt: createdAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$EntityLinksTable, EntityLink>(table),
                  BaseReferences<_$AppDatabase, $EntityLinksTable, EntityLink>(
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

typedef $$EntityLinksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $EntityLinksTable,
      EntityLink,
      $$EntityLinksTableFilterComposer,
      $$EntityLinksTableOrderingComposer,
      $$EntityLinksTableAnnotationComposer,
      $$EntityLinksTableCreateCompanionBuilder,
      $$EntityLinksTableUpdateCompanionBuilder,
      (
        EntityLink,
        BaseReferences<_$AppDatabase, $EntityLinksTable, EntityLink>,
      ),
      EntityLink,
      PrefetchHooks Function()
    >;
typedef $$AppSettingsTableCreateCompanionBuilder =
    AppSettingsCompanion Function({
      Value<String> id,
      Value<int> autoUrgentDays,
      Value<int> habitAtRiskHour,
      Value<bool> dailyHabitsReminderEnabled,
      Value<String> dailyHabitsReminderTime,
      Value<String> defaultTaskRemindersJson,
      Value<String> accentColorToken,
      Value<String?> syncFolderPath,
      required String deviceId,
      Value<String> globalHotkey,
      Value<bool> minimizeToTray,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$AppSettingsTableUpdateCompanionBuilder =
    AppSettingsCompanion Function({
      Value<String> id,
      Value<int> autoUrgentDays,
      Value<int> habitAtRiskHour,
      Value<bool> dailyHabitsReminderEnabled,
      Value<String> dailyHabitsReminderTime,
      Value<String> defaultTaskRemindersJson,
      Value<String> accentColorToken,
      Value<String?> syncFolderPath,
      Value<String> deviceId,
      Value<String> globalHotkey,
      Value<bool> minimizeToTray,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$AppSettingsTableFilterComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableFilterComposer({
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

  ColumnFilters<int> get autoUrgentDays => $composableBuilder(
    column: $table.autoUrgentDays,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get habitAtRiskHour => $composableBuilder(
    column: $table.habitAtRiskHour,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get dailyHabitsReminderEnabled => $composableBuilder(
    column: $table.dailyHabitsReminderEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dailyHabitsReminderTime => $composableBuilder(
    column: $table.dailyHabitsReminderTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get defaultTaskRemindersJson => $composableBuilder(
    column: $table.defaultTaskRemindersJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get accentColorToken => $composableBuilder(
    column: $table.accentColorToken,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get syncFolderPath => $composableBuilder(
    column: $table.syncFolderPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get globalHotkey => $composableBuilder(
    column: $table.globalHotkey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get minimizeToTray => $composableBuilder(
    column: $table.minimizeToTray,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AppSettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableOrderingComposer({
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

  ColumnOrderings<int> get autoUrgentDays => $composableBuilder(
    column: $table.autoUrgentDays,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get habitAtRiskHour => $composableBuilder(
    column: $table.habitAtRiskHour,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get dailyHabitsReminderEnabled => $composableBuilder(
    column: $table.dailyHabitsReminderEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dailyHabitsReminderTime => $composableBuilder(
    column: $table.dailyHabitsReminderTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get defaultTaskRemindersJson => $composableBuilder(
    column: $table.defaultTaskRemindersJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get accentColorToken => $composableBuilder(
    column: $table.accentColorToken,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get syncFolderPath => $composableBuilder(
    column: $table.syncFolderPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get globalHotkey => $composableBuilder(
    column: $table.globalHotkey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get minimizeToTray => $composableBuilder(
    column: $table.minimizeToTray,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AppSettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get autoUrgentDays => $composableBuilder(
    column: $table.autoUrgentDays,
    builder: (column) => column,
  );

  GeneratedColumn<int> get habitAtRiskHour => $composableBuilder(
    column: $table.habitAtRiskHour,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get dailyHabitsReminderEnabled => $composableBuilder(
    column: $table.dailyHabitsReminderEnabled,
    builder: (column) => column,
  );

  GeneratedColumn<String> get dailyHabitsReminderTime => $composableBuilder(
    column: $table.dailyHabitsReminderTime,
    builder: (column) => column,
  );

  GeneratedColumn<String> get defaultTaskRemindersJson => $composableBuilder(
    column: $table.defaultTaskRemindersJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get accentColorToken => $composableBuilder(
    column: $table.accentColorToken,
    builder: (column) => column,
  );

  GeneratedColumn<String> get syncFolderPath => $composableBuilder(
    column: $table.syncFolderPath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<String> get globalHotkey => $composableBuilder(
    column: $table.globalHotkey,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get minimizeToTray => $composableBuilder(
    column: $table.minimizeToTray,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$AppSettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AppSettingsTable,
          AppSettingsRecord,
          $$AppSettingsTableFilterComposer,
          $$AppSettingsTableOrderingComposer,
          $$AppSettingsTableAnnotationComposer,
          $$AppSettingsTableCreateCompanionBuilder,
          $$AppSettingsTableUpdateCompanionBuilder,
          (
            AppSettingsRecord,
            BaseReferences<_$AppDatabase, $AppSettingsTable, AppSettingsRecord>,
          ),
          AppSettingsRecord,
          PrefetchHooks Function()
        > {
  $$AppSettingsTableTableManager(_$AppDatabase db, $AppSettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AppSettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AppSettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AppSettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int> autoUrgentDays = const Value.absent(),
                Value<int> habitAtRiskHour = const Value.absent(),
                Value<bool> dailyHabitsReminderEnabled = const Value.absent(),
                Value<String> dailyHabitsReminderTime = const Value.absent(),
                Value<String> defaultTaskRemindersJson = const Value.absent(),
                Value<String> accentColorToken = const Value.absent(),
                Value<String?> syncFolderPath = const Value.absent(),
                Value<String> deviceId = const Value.absent(),
                Value<String> globalHotkey = const Value.absent(),
                Value<bool> minimizeToTray = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AppSettingsCompanion(
                id: id,
                autoUrgentDays: autoUrgentDays,
                habitAtRiskHour: habitAtRiskHour,
                dailyHabitsReminderEnabled: dailyHabitsReminderEnabled,
                dailyHabitsReminderTime: dailyHabitsReminderTime,
                defaultTaskRemindersJson: defaultTaskRemindersJson,
                accentColorToken: accentColorToken,
                syncFolderPath: syncFolderPath,
                deviceId: deviceId,
                globalHotkey: globalHotkey,
                minimizeToTray: minimizeToTray,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int> autoUrgentDays = const Value.absent(),
                Value<int> habitAtRiskHour = const Value.absent(),
                Value<bool> dailyHabitsReminderEnabled = const Value.absent(),
                Value<String> dailyHabitsReminderTime = const Value.absent(),
                Value<String> defaultTaskRemindersJson = const Value.absent(),
                Value<String> accentColorToken = const Value.absent(),
                Value<String?> syncFolderPath = const Value.absent(),
                required String deviceId,
                Value<String> globalHotkey = const Value.absent(),
                Value<bool> minimizeToTray = const Value.absent(),
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => AppSettingsCompanion.insert(
                id: id,
                autoUrgentDays: autoUrgentDays,
                habitAtRiskHour: habitAtRiskHour,
                dailyHabitsReminderEnabled: dailyHabitsReminderEnabled,
                dailyHabitsReminderTime: dailyHabitsReminderTime,
                defaultTaskRemindersJson: defaultTaskRemindersJson,
                accentColorToken: accentColorToken,
                syncFolderPath: syncFolderPath,
                deviceId: deviceId,
                globalHotkey: globalHotkey,
                minimizeToTray: minimizeToTray,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AppSettingsTable, AppSettingsRecord>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $AppSettingsTable,
                    AppSettingsRecord
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AppSettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AppSettingsTable,
      AppSettingsRecord,
      $$AppSettingsTableFilterComposer,
      $$AppSettingsTableOrderingComposer,
      $$AppSettingsTableAnnotationComposer,
      $$AppSettingsTableCreateCompanionBuilder,
      $$AppSettingsTableUpdateCompanionBuilder,
      (
        AppSettingsRecord,
        BaseReferences<_$AppDatabase, $AppSettingsTable, AppSettingsRecord>,
      ),
      AppSettingsRecord,
      PrefetchHooks Function()
    >;
typedef $$ProjectsTableCreateCompanionBuilder = ProjectsCompanion Function({
  required String id,
  Value<String?> areaId,
  required String name,
  Value<String?> descriptionMd,
  Value<String?> icon,
  Value<String?> colorToken,
  Value<String> status,
  Value<bool> useStatusSections,
  Value<String?> visibleStatusesJson,
  Value<String?> filterJson,
  Value<bool> isMultiwork,
  Value<String?> ownerMemberId,
  Value<String?> currentMemberId,
  Value<String?> currentMemberNickname,
  required String sortOrder,
  required int createdAt,
  required int updatedAt,
  Value<int?> deletedAt,
  Value<int> rowid,
});
typedef $$ProjectsTableUpdateCompanionBuilder = ProjectsCompanion Function({
  Value<String> id,
  Value<String?> areaId,
  Value<String> name,
  Value<String?> descriptionMd,
  Value<String?> icon,
  Value<String?> colorToken,
  Value<String> status,
  Value<bool> useStatusSections,
  Value<String?> visibleStatusesJson,
  Value<String?> filterJson,
  Value<bool> isMultiwork,
  Value<String?> ownerMemberId,
  Value<String?> currentMemberId,
  Value<String?> currentMemberNickname,
  Value<String> sortOrder,
  Value<int> createdAt,
  Value<int> updatedAt,
  Value<int?> deletedAt,
  Value<int> rowid,
});

class $$ProjectsTableFilterComposer
    extends Composer<_$AppDatabase, $ProjectsTable> {
  $$ProjectsTableFilterComposer({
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

  ColumnFilters<String> get areaId => $composableBuilder(
    column: $table.areaId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get descriptionMd => $composableBuilder(
    column: $table.descriptionMd,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get colorToken => $composableBuilder(
    column: $table.colorToken,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get useStatusSections => $composableBuilder(
    column: $table.useStatusSections,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get visibleStatusesJson => $composableBuilder(
    column: $table.visibleStatusesJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get filterJson => $composableBuilder(
    column: $table.filterJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isMultiwork => $composableBuilder(
    column: $table.isMultiwork,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerMemberId => $composableBuilder(
    column: $table.ownerMemberId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get currentMemberId => $composableBuilder(
    column: $table.currentMemberId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get currentMemberNickname => $composableBuilder(
    column: $table.currentMemberNickname,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ProjectsTableOrderingComposer
    extends Composer<_$AppDatabase, $ProjectsTable> {
  $$ProjectsTableOrderingComposer({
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

  ColumnOrderings<String> get areaId => $composableBuilder(
    column: $table.areaId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get descriptionMd => $composableBuilder(
    column: $table.descriptionMd,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get colorToken => $composableBuilder(
    column: $table.colorToken,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get useStatusSections => $composableBuilder(
    column: $table.useStatusSections,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get visibleStatusesJson => $composableBuilder(
    column: $table.visibleStatusesJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get filterJson => $composableBuilder(
    column: $table.filterJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isMultiwork => $composableBuilder(
    column: $table.isMultiwork,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerMemberId => $composableBuilder(
    column: $table.ownerMemberId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get currentMemberId => $composableBuilder(
    column: $table.currentMemberId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get currentMemberNickname => $composableBuilder(
    column: $table.currentMemberNickname,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ProjectsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ProjectsTable> {
  $$ProjectsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get areaId =>
      $composableBuilder(column: $table.areaId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get descriptionMd => $composableBuilder(
    column: $table.descriptionMd,
    builder: (column) => column,
  );

  GeneratedColumn<String> get icon =>
      $composableBuilder(column: $table.icon, builder: (column) => column);

  GeneratedColumn<String> get colorToken => $composableBuilder(
    column: $table.colorToken,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<bool> get useStatusSections => $composableBuilder(
    column: $table.useStatusSections,
    builder: (column) => column,
  );

  GeneratedColumn<String> get visibleStatusesJson => $composableBuilder(
    column: $table.visibleStatusesJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get filterJson => $composableBuilder(
    column: $table.filterJson,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isMultiwork => $composableBuilder(
    column: $table.isMultiwork,
    builder: (column) => column,
  );

  GeneratedColumn<String> get ownerMemberId => $composableBuilder(
    column: $table.ownerMemberId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get currentMemberId => $composableBuilder(
    column: $table.currentMemberId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get currentMemberNickname => $composableBuilder(
    column: $table.currentMemberNickname,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);
}

class $$ProjectsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ProjectsTable,
          Project,
          $$ProjectsTableFilterComposer,
          $$ProjectsTableOrderingComposer,
          $$ProjectsTableAnnotationComposer,
          $$ProjectsTableCreateCompanionBuilder,
          $$ProjectsTableUpdateCompanionBuilder,
          (Project, BaseReferences<_$AppDatabase, $ProjectsTable, Project>),
          Project,
          PrefetchHooks Function()
        > {
  $$ProjectsTableTableManager(_$AppDatabase db, $ProjectsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ProjectsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ProjectsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ProjectsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> areaId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> descriptionMd = const Value.absent(),
                Value<String?> icon = const Value.absent(),
                Value<String?> colorToken = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<bool> useStatusSections = const Value.absent(),
                Value<String?> visibleStatusesJson = const Value.absent(),
                Value<String?> filterJson = const Value.absent(),
                Value<bool> isMultiwork = const Value.absent(),
                Value<String?> ownerMemberId = const Value.absent(),
                Value<String?> currentMemberId = const Value.absent(),
                Value<String?> currentMemberNickname = const Value.absent(),
                Value<String> sortOrder = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProjectsCompanion(
                id: id,
                areaId: areaId,
                name: name,
                descriptionMd: descriptionMd,
                icon: icon,
                colorToken: colorToken,
                status: status,
                useStatusSections: useStatusSections,
                visibleStatusesJson: visibleStatusesJson,
                filterJson: filterJson,
                isMultiwork: isMultiwork,
                ownerMemberId: ownerMemberId,
                currentMemberId: currentMemberId,
                currentMemberNickname: currentMemberNickname,
                sortOrder: sortOrder,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> areaId = const Value.absent(),
                required String name,
                Value<String?> descriptionMd = const Value.absent(),
                Value<String?> icon = const Value.absent(),
                Value<String?> colorToken = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<bool> useStatusSections = const Value.absent(),
                Value<String?> visibleStatusesJson = const Value.absent(),
                Value<String?> filterJson = const Value.absent(),
                Value<bool> isMultiwork = const Value.absent(),
                Value<String?> ownerMemberId = const Value.absent(),
                Value<String?> currentMemberId = const Value.absent(),
                Value<String?> currentMemberNickname = const Value.absent(),
                required String sortOrder,
                required int createdAt,
                required int updatedAt,
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProjectsCompanion.insert(
                id: id,
                areaId: areaId,
                name: name,
                descriptionMd: descriptionMd,
                icon: icon,
                colorToken: colorToken,
                status: status,
                useStatusSections: useStatusSections,
                visibleStatusesJson: visibleStatusesJson,
                filterJson: filterJson,
                isMultiwork: isMultiwork,
                ownerMemberId: ownerMemberId,
                currentMemberId: currentMemberId,
                currentMemberNickname: currentMemberNickname,
                sortOrder: sortOrder,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ProjectsTable, Project>(table),
                  BaseReferences<_$AppDatabase, $ProjectsTable, Project>(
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

typedef $$ProjectsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ProjectsTable,
      Project,
      $$ProjectsTableFilterComposer,
      $$ProjectsTableOrderingComposer,
      $$ProjectsTableAnnotationComposer,
      $$ProjectsTableCreateCompanionBuilder,
      $$ProjectsTableUpdateCompanionBuilder,
      (Project, BaseReferences<_$AppDatabase, $ProjectsTable, Project>),
      Project,
      PrefetchHooks Function()
    >;
typedef $$SectionsTableCreateCompanionBuilder = SectionsCompanion Function({
  required String id,
  required String projectId,
  required String name,
  required String sortOrder,
  required int createdAt,
  Value<int?> deletedAt,
  Value<int> rowid,
});
typedef $$SectionsTableUpdateCompanionBuilder = SectionsCompanion Function({
  Value<String> id,
  Value<String> projectId,
  Value<String> name,
  Value<String> sortOrder,
  Value<int> createdAt,
  Value<int?> deletedAt,
  Value<int> rowid,
});

class $$SectionsTableFilterComposer
    extends Composer<_$AppDatabase, $SectionsTable> {
  $$SectionsTableFilterComposer({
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

  ColumnFilters<String> get projectId => $composableBuilder(
    column: $table.projectId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SectionsTableOrderingComposer
    extends Composer<_$AppDatabase, $SectionsTable> {
  $$SectionsTableOrderingComposer({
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

  ColumnOrderings<String> get projectId => $composableBuilder(
    column: $table.projectId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SectionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SectionsTable> {
  $$SectionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get projectId =>
      $composableBuilder(column: $table.projectId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);
}

class $$SectionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SectionsTable,
          Section,
          $$SectionsTableFilterComposer,
          $$SectionsTableOrderingComposer,
          $$SectionsTableAnnotationComposer,
          $$SectionsTableCreateCompanionBuilder,
          $$SectionsTableUpdateCompanionBuilder,
          (Section, BaseReferences<_$AppDatabase, $SectionsTable, Section>),
          Section,
          PrefetchHooks Function()
        > {
  $$SectionsTableTableManager(_$AppDatabase db, $SectionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SectionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SectionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SectionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> projectId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> sortOrder = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SectionsCompanion(
                id: id,
                projectId: projectId,
                name: name,
                sortOrder: sortOrder,
                createdAt: createdAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String projectId,
                required String name,
                required String sortOrder,
                required int createdAt,
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SectionsCompanion.insert(
                id: id,
                projectId: projectId,
                name: name,
                sortOrder: sortOrder,
                createdAt: createdAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SectionsTable, Section>(table),
                  BaseReferences<_$AppDatabase, $SectionsTable, Section>(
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

typedef $$SectionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SectionsTable,
      Section,
      $$SectionsTableFilterComposer,
      $$SectionsTableOrderingComposer,
      $$SectionsTableAnnotationComposer,
      $$SectionsTableCreateCompanionBuilder,
      $$SectionsTableUpdateCompanionBuilder,
      (Section, BaseReferences<_$AppDatabase, $SectionsTable, Section>),
      Section,
      PrefetchHooks Function()
    >;
typedef $$TasksTableCreateCompanionBuilder = TasksCompanion Function({
  required String id,
  required String title,
  Value<String?> descriptionMd,
  Value<String?> areaId,
  Value<String?> projectId,
  Value<String?> sectionId,
  Value<String> status,
  Value<bool> isImportant,
  Value<bool> isUrgent,
  Value<bool> suppressAutoUrgent,
  Value<bool> isEvent,
  Value<String?> scheduledDate,
  Value<String?> scheduledTime,
  Value<String?> deadline,
  Value<String?> recurrenceJson,
  Value<String?> reminderOffsetsJson,
  Value<String?> linkedHabitId,
  Value<String?> assigneeMemberId,
  Value<String?> creatorMemberId,
  Value<String?> completedByMemberId,
  required String sortOrder,
  Value<int?> completedAt,
  required int createdAt,
  required int updatedAt,
  Value<int?> deletedAt,
  Value<int> rowid,
});
typedef $$TasksTableUpdateCompanionBuilder = TasksCompanion Function({
  Value<String> id,
  Value<String> title,
  Value<String?> descriptionMd,
  Value<String?> areaId,
  Value<String?> projectId,
  Value<String?> sectionId,
  Value<String> status,
  Value<bool> isImportant,
  Value<bool> isUrgent,
  Value<bool> suppressAutoUrgent,
  Value<bool> isEvent,
  Value<String?> scheduledDate,
  Value<String?> scheduledTime,
  Value<String?> deadline,
  Value<String?> recurrenceJson,
  Value<String?> reminderOffsetsJson,
  Value<String?> linkedHabitId,
  Value<String?> assigneeMemberId,
  Value<String?> creatorMemberId,
  Value<String?> completedByMemberId,
  Value<String> sortOrder,
  Value<int?> completedAt,
  Value<int> createdAt,
  Value<int> updatedAt,
  Value<int?> deletedAt,
  Value<int> rowid,
});

class $$TasksTableFilterComposer extends Composer<_$AppDatabase, $TasksTable> {
  $$TasksTableFilterComposer({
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

  ColumnFilters<String> get descriptionMd => $composableBuilder(
    column: $table.descriptionMd,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get areaId => $composableBuilder(
    column: $table.areaId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get projectId => $composableBuilder(
    column: $table.projectId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sectionId => $composableBuilder(
    column: $table.sectionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isImportant => $composableBuilder(
    column: $table.isImportant,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isUrgent => $composableBuilder(
    column: $table.isUrgent,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get suppressAutoUrgent => $composableBuilder(
    column: $table.suppressAutoUrgent,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isEvent => $composableBuilder(
    column: $table.isEvent,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get scheduledDate => $composableBuilder(
    column: $table.scheduledDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get scheduledTime => $composableBuilder(
    column: $table.scheduledTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deadline => $composableBuilder(
    column: $table.deadline,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get recurrenceJson => $composableBuilder(
    column: $table.recurrenceJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reminderOffsetsJson => $composableBuilder(
    column: $table.reminderOffsetsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get linkedHabitId => $composableBuilder(
    column: $table.linkedHabitId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get assigneeMemberId => $composableBuilder(
    column: $table.assigneeMemberId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get creatorMemberId => $composableBuilder(
    column: $table.creatorMemberId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get completedByMemberId => $composableBuilder(
    column: $table.completedByMemberId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TasksTableOrderingComposer
    extends Composer<_$AppDatabase, $TasksTable> {
  $$TasksTableOrderingComposer({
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

  ColumnOrderings<String> get descriptionMd => $composableBuilder(
    column: $table.descriptionMd,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get areaId => $composableBuilder(
    column: $table.areaId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get projectId => $composableBuilder(
    column: $table.projectId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sectionId => $composableBuilder(
    column: $table.sectionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isImportant => $composableBuilder(
    column: $table.isImportant,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isUrgent => $composableBuilder(
    column: $table.isUrgent,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get suppressAutoUrgent => $composableBuilder(
    column: $table.suppressAutoUrgent,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isEvent => $composableBuilder(
    column: $table.isEvent,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get scheduledDate => $composableBuilder(
    column: $table.scheduledDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get scheduledTime => $composableBuilder(
    column: $table.scheduledTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deadline => $composableBuilder(
    column: $table.deadline,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get recurrenceJson => $composableBuilder(
    column: $table.recurrenceJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reminderOffsetsJson => $composableBuilder(
    column: $table.reminderOffsetsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get linkedHabitId => $composableBuilder(
    column: $table.linkedHabitId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get assigneeMemberId => $composableBuilder(
    column: $table.assigneeMemberId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get creatorMemberId => $composableBuilder(
    column: $table.creatorMemberId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get completedByMemberId => $composableBuilder(
    column: $table.completedByMemberId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TasksTableAnnotationComposer
    extends Composer<_$AppDatabase, $TasksTable> {
  $$TasksTableAnnotationComposer({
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

  GeneratedColumn<String> get descriptionMd => $composableBuilder(
    column: $table.descriptionMd,
    builder: (column) => column,
  );

  GeneratedColumn<String> get areaId =>
      $composableBuilder(column: $table.areaId, builder: (column) => column);

  GeneratedColumn<String> get projectId =>
      $composableBuilder(column: $table.projectId, builder: (column) => column);

  GeneratedColumn<String> get sectionId =>
      $composableBuilder(column: $table.sectionId, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<bool> get isImportant => $composableBuilder(
    column: $table.isImportant,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isUrgent =>
      $composableBuilder(column: $table.isUrgent, builder: (column) => column);

  GeneratedColumn<bool> get suppressAutoUrgent => $composableBuilder(
    column: $table.suppressAutoUrgent,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isEvent =>
      $composableBuilder(column: $table.isEvent, builder: (column) => column);

  GeneratedColumn<String> get scheduledDate => $composableBuilder(
    column: $table.scheduledDate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get scheduledTime => $composableBuilder(
    column: $table.scheduledTime,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deadline =>
      $composableBuilder(column: $table.deadline, builder: (column) => column);

  GeneratedColumn<String> get recurrenceJson => $composableBuilder(
    column: $table.recurrenceJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get reminderOffsetsJson => $composableBuilder(
    column: $table.reminderOffsetsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get linkedHabitId => $composableBuilder(
    column: $table.linkedHabitId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get assigneeMemberId => $composableBuilder(
    column: $table.assigneeMemberId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get creatorMemberId => $composableBuilder(
    column: $table.creatorMemberId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get completedByMemberId => $composableBuilder(
    column: $table.completedByMemberId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<int> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);
}

class $$TasksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TasksTable,
          Task,
          $$TasksTableFilterComposer,
          $$TasksTableOrderingComposer,
          $$TasksTableAnnotationComposer,
          $$TasksTableCreateCompanionBuilder,
          $$TasksTableUpdateCompanionBuilder,
          (Task, BaseReferences<_$AppDatabase, $TasksTable, Task>),
          Task,
          PrefetchHooks Function()
        > {
  $$TasksTableTableManager(_$AppDatabase db, $TasksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TasksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TasksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TasksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String?> descriptionMd = const Value.absent(),
                Value<String?> areaId = const Value.absent(),
                Value<String?> projectId = const Value.absent(),
                Value<String?> sectionId = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<bool> isImportant = const Value.absent(),
                Value<bool> isUrgent = const Value.absent(),
                Value<bool> suppressAutoUrgent = const Value.absent(),
                Value<bool> isEvent = const Value.absent(),
                Value<String?> scheduledDate = const Value.absent(),
                Value<String?> scheduledTime = const Value.absent(),
                Value<String?> deadline = const Value.absent(),
                Value<String?> recurrenceJson = const Value.absent(),
                Value<String?> reminderOffsetsJson = const Value.absent(),
                Value<String?> linkedHabitId = const Value.absent(),
                Value<String?> assigneeMemberId = const Value.absent(),
                Value<String?> creatorMemberId = const Value.absent(),
                Value<String?> completedByMemberId = const Value.absent(),
                Value<String> sortOrder = const Value.absent(),
                Value<int?> completedAt = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TasksCompanion(
                id: id,
                title: title,
                descriptionMd: descriptionMd,
                areaId: areaId,
                projectId: projectId,
                sectionId: sectionId,
                status: status,
                isImportant: isImportant,
                isUrgent: isUrgent,
                suppressAutoUrgent: suppressAutoUrgent,
                isEvent: isEvent,
                scheduledDate: scheduledDate,
                scheduledTime: scheduledTime,
                deadline: deadline,
                recurrenceJson: recurrenceJson,
                reminderOffsetsJson: reminderOffsetsJson,
                linkedHabitId: linkedHabitId,
                assigneeMemberId: assigneeMemberId,
                creatorMemberId: creatorMemberId,
                completedByMemberId: completedByMemberId,
                sortOrder: sortOrder,
                completedAt: completedAt,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String title,
                Value<String?> descriptionMd = const Value.absent(),
                Value<String?> areaId = const Value.absent(),
                Value<String?> projectId = const Value.absent(),
                Value<String?> sectionId = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<bool> isImportant = const Value.absent(),
                Value<bool> isUrgent = const Value.absent(),
                Value<bool> suppressAutoUrgent = const Value.absent(),
                Value<bool> isEvent = const Value.absent(),
                Value<String?> scheduledDate = const Value.absent(),
                Value<String?> scheduledTime = const Value.absent(),
                Value<String?> deadline = const Value.absent(),
                Value<String?> recurrenceJson = const Value.absent(),
                Value<String?> reminderOffsetsJson = const Value.absent(),
                Value<String?> linkedHabitId = const Value.absent(),
                Value<String?> assigneeMemberId = const Value.absent(),
                Value<String?> creatorMemberId = const Value.absent(),
                Value<String?> completedByMemberId = const Value.absent(),
                required String sortOrder,
                Value<int?> completedAt = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TasksCompanion.insert(
                id: id,
                title: title,
                descriptionMd: descriptionMd,
                areaId: areaId,
                projectId: projectId,
                sectionId: sectionId,
                status: status,
                isImportant: isImportant,
                isUrgent: isUrgent,
                suppressAutoUrgent: suppressAutoUrgent,
                isEvent: isEvent,
                scheduledDate: scheduledDate,
                scheduledTime: scheduledTime,
                deadline: deadline,
                recurrenceJson: recurrenceJson,
                reminderOffsetsJson: reminderOffsetsJson,
                linkedHabitId: linkedHabitId,
                assigneeMemberId: assigneeMemberId,
                creatorMemberId: creatorMemberId,
                completedByMemberId: completedByMemberId,
                sortOrder: sortOrder,
                completedAt: completedAt,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TasksTable, Task>(table),
                  BaseReferences<_$AppDatabase, $TasksTable, Task>(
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

typedef $$TasksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TasksTable,
      Task,
      $$TasksTableFilterComposer,
      $$TasksTableOrderingComposer,
      $$TasksTableAnnotationComposer,
      $$TasksTableCreateCompanionBuilder,
      $$TasksTableUpdateCompanionBuilder,
      (Task, BaseReferences<_$AppDatabase, $TasksTable, Task>),
      Task,
      PrefetchHooks Function()
    >;
typedef $$SubtasksTableCreateCompanionBuilder = SubtasksCompanion Function({
  required String id,
  required String taskId,
  required String title,
  Value<bool> isDone,
  required String sortOrder,
  required int createdAt,
  Value<int?> deletedAt,
  Value<int> rowid,
});
typedef $$SubtasksTableUpdateCompanionBuilder = SubtasksCompanion Function({
  Value<String> id,
  Value<String> taskId,
  Value<String> title,
  Value<bool> isDone,
  Value<String> sortOrder,
  Value<int> createdAt,
  Value<int?> deletedAt,
  Value<int> rowid,
});

class $$SubtasksTableFilterComposer
    extends Composer<_$AppDatabase, $SubtasksTable> {
  $$SubtasksTableFilterComposer({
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

  ColumnFilters<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDone => $composableBuilder(
    column: $table.isDone,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SubtasksTableOrderingComposer
    extends Composer<_$AppDatabase, $SubtasksTable> {
  $$SubtasksTableOrderingComposer({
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

  ColumnOrderings<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDone => $composableBuilder(
    column: $table.isDone,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SubtasksTableAnnotationComposer
    extends Composer<_$AppDatabase, $SubtasksTable> {
  $$SubtasksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get taskId =>
      $composableBuilder(column: $table.taskId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<bool> get isDone =>
      $composableBuilder(column: $table.isDone, builder: (column) => column);

  GeneratedColumn<String> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);
}

class $$SubtasksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SubtasksTable,
          Subtask,
          $$SubtasksTableFilterComposer,
          $$SubtasksTableOrderingComposer,
          $$SubtasksTableAnnotationComposer,
          $$SubtasksTableCreateCompanionBuilder,
          $$SubtasksTableUpdateCompanionBuilder,
          (Subtask, BaseReferences<_$AppDatabase, $SubtasksTable, Subtask>),
          Subtask,
          PrefetchHooks Function()
        > {
  $$SubtasksTableTableManager(_$AppDatabase db, $SubtasksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SubtasksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SubtasksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SubtasksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> taskId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<bool> isDone = const Value.absent(),
                Value<String> sortOrder = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SubtasksCompanion(
                id: id,
                taskId: taskId,
                title: title,
                isDone: isDone,
                sortOrder: sortOrder,
                createdAt: createdAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String taskId,
                required String title,
                Value<bool> isDone = const Value.absent(),
                required String sortOrder,
                required int createdAt,
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SubtasksCompanion.insert(
                id: id,
                taskId: taskId,
                title: title,
                isDone: isDone,
                sortOrder: sortOrder,
                createdAt: createdAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SubtasksTable, Subtask>(table),
                  BaseReferences<_$AppDatabase, $SubtasksTable, Subtask>(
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

typedef $$SubtasksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SubtasksTable,
      Subtask,
      $$SubtasksTableFilterComposer,
      $$SubtasksTableOrderingComposer,
      $$SubtasksTableAnnotationComposer,
      $$SubtasksTableCreateCompanionBuilder,
      $$SubtasksTableUpdateCompanionBuilder,
      (Subtask, BaseReferences<_$AppDatabase, $SubtasksTable, Subtask>),
      Subtask,
      PrefetchHooks Function()
    >;
typedef $$TaskTagsTableCreateCompanionBuilder = TaskTagsCompanion Function({
  required String taskId,
  required String tagId,
  Value<int?> deletedAt,
  Value<int> rowid,
});
typedef $$TaskTagsTableUpdateCompanionBuilder = TaskTagsCompanion Function({
  Value<String> taskId,
  Value<String> tagId,
  Value<int?> deletedAt,
  Value<int> rowid,
});

class $$TaskTagsTableFilterComposer
    extends Composer<_$AppDatabase, $TaskTagsTable> {
  $$TaskTagsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tagId => $composableBuilder(
    column: $table.tagId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TaskTagsTableOrderingComposer
    extends Composer<_$AppDatabase, $TaskTagsTable> {
  $$TaskTagsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tagId => $composableBuilder(
    column: $table.tagId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TaskTagsTableAnnotationComposer
    extends Composer<_$AppDatabase, $TaskTagsTable> {
  $$TaskTagsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get taskId =>
      $composableBuilder(column: $table.taskId, builder: (column) => column);

  GeneratedColumn<String> get tagId =>
      $composableBuilder(column: $table.tagId, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);
}

class $$TaskTagsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TaskTagsTable,
          TaskTag,
          $$TaskTagsTableFilterComposer,
          $$TaskTagsTableOrderingComposer,
          $$TaskTagsTableAnnotationComposer,
          $$TaskTagsTableCreateCompanionBuilder,
          $$TaskTagsTableUpdateCompanionBuilder,
          (TaskTag, BaseReferences<_$AppDatabase, $TaskTagsTable, TaskTag>),
          TaskTag,
          PrefetchHooks Function()
        > {
  $$TaskTagsTableTableManager(_$AppDatabase db, $TaskTagsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TaskTagsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TaskTagsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TaskTagsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> taskId = const Value.absent(),
                Value<String> tagId = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TaskTagsCompanion(
                taskId: taskId,
                tagId: tagId,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String taskId,
                required String tagId,
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TaskTagsCompanion.insert(
                taskId: taskId,
                tagId: tagId,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TaskTagsTable, TaskTag>(table),
                  BaseReferences<_$AppDatabase, $TaskTagsTable, TaskTag>(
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

typedef $$TaskTagsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TaskTagsTable,
      TaskTag,
      $$TaskTagsTableFilterComposer,
      $$TaskTagsTableOrderingComposer,
      $$TaskTagsTableAnnotationComposer,
      $$TaskTagsTableCreateCompanionBuilder,
      $$TaskTagsTableUpdateCompanionBuilder,
      (TaskTag, BaseReferences<_$AppDatabase, $TaskTagsTable, TaskTag>),
      TaskTag,
      PrefetchHooks Function()
    >;
typedef $$SavedFiltersTableCreateCompanionBuilder =
    SavedFiltersCompanion Function({
      required String id,
      required String name,
      required String filterConfigJson,
      required String sortOrder,
      Value<int?> deletedAt,
      Value<int> rowid,
    });
typedef $$SavedFiltersTableUpdateCompanionBuilder =
    SavedFiltersCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> filterConfigJson,
      Value<String> sortOrder,
      Value<int?> deletedAt,
      Value<int> rowid,
    });

class $$SavedFiltersTableFilterComposer
    extends Composer<_$AppDatabase, $SavedFiltersTable> {
  $$SavedFiltersTableFilterComposer({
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

  ColumnFilters<String> get filterConfigJson => $composableBuilder(
    column: $table.filterConfigJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SavedFiltersTableOrderingComposer
    extends Composer<_$AppDatabase, $SavedFiltersTable> {
  $$SavedFiltersTableOrderingComposer({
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

  ColumnOrderings<String> get filterConfigJson => $composableBuilder(
    column: $table.filterConfigJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SavedFiltersTableAnnotationComposer
    extends Composer<_$AppDatabase, $SavedFiltersTable> {
  $$SavedFiltersTableAnnotationComposer({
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

  GeneratedColumn<String> get filterConfigJson => $composableBuilder(
    column: $table.filterConfigJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);
}

class $$SavedFiltersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SavedFiltersTable,
          SavedFilter,
          $$SavedFiltersTableFilterComposer,
          $$SavedFiltersTableOrderingComposer,
          $$SavedFiltersTableAnnotationComposer,
          $$SavedFiltersTableCreateCompanionBuilder,
          $$SavedFiltersTableUpdateCompanionBuilder,
          (
            SavedFilter,
            BaseReferences<_$AppDatabase, $SavedFiltersTable, SavedFilter>,
          ),
          SavedFilter,
          PrefetchHooks Function()
        > {
  $$SavedFiltersTableTableManager(_$AppDatabase db, $SavedFiltersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SavedFiltersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SavedFiltersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SavedFiltersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> filterConfigJson = const Value.absent(),
                Value<String> sortOrder = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SavedFiltersCompanion(
                id: id,
                name: name,
                filterConfigJson: filterConfigJson,
                sortOrder: sortOrder,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String filterConfigJson,
                required String sortOrder,
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SavedFiltersCompanion.insert(
                id: id,
                name: name,
                filterConfigJson: filterConfigJson,
                sortOrder: sortOrder,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SavedFiltersTable, SavedFilter>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $SavedFiltersTable,
                    SavedFilter
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SavedFiltersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SavedFiltersTable,
      SavedFilter,
      $$SavedFiltersTableFilterComposer,
      $$SavedFiltersTableOrderingComposer,
      $$SavedFiltersTableAnnotationComposer,
      $$SavedFiltersTableCreateCompanionBuilder,
      $$SavedFiltersTableUpdateCompanionBuilder,
      (
        SavedFilter,
        BaseReferences<_$AppDatabase, $SavedFiltersTable, SavedFilter>,
      ),
      SavedFilter,
      PrefetchHooks Function()
    >;
typedef $$HabitsTableCreateCompanionBuilder = HabitsCompanion Function({
  required String id,
  required String name,
  Value<String> icon,
  Value<String> colorToken,
  Value<String?> areaId,
  Value<String> habitType,
  Value<String> scheduleType,
  Value<int?> targetPerWeek,
  Value<int?> weekdaysMask,
  Value<int?> intervalDays,
  required String anchorDate,
  Value<String> timeOfDay,
  Value<double?> targetValue,
  Value<double?> stepValue,
  Value<String?> unit,
  Value<String?> reminderTime,
  Value<int?> reminderWeekdaysMask,
  Value<String?> reminderDate,
  Value<String?> courseStartDate,
  Value<int?> courseDurationDays,
  Value<String?> description,
  required String sortOrder,
  Value<bool> isArchived,
  required int createdAt,
  required int updatedAt,
  Value<int?> deletedAt,
  Value<int> rowid,
});
typedef $$HabitsTableUpdateCompanionBuilder = HabitsCompanion Function({
  Value<String> id,
  Value<String> name,
  Value<String> icon,
  Value<String> colorToken,
  Value<String?> areaId,
  Value<String> habitType,
  Value<String> scheduleType,
  Value<int?> targetPerWeek,
  Value<int?> weekdaysMask,
  Value<int?> intervalDays,
  Value<String> anchorDate,
  Value<String> timeOfDay,
  Value<double?> targetValue,
  Value<double?> stepValue,
  Value<String?> unit,
  Value<String?> reminderTime,
  Value<int?> reminderWeekdaysMask,
  Value<String?> reminderDate,
  Value<String?> courseStartDate,
  Value<int?> courseDurationDays,
  Value<String?> description,
  Value<String> sortOrder,
  Value<bool> isArchived,
  Value<int> createdAt,
  Value<int> updatedAt,
  Value<int?> deletedAt,
  Value<int> rowid,
});

class $$HabitsTableFilterComposer
    extends Composer<_$AppDatabase, $HabitsTable> {
  $$HabitsTableFilterComposer({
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

  ColumnFilters<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get colorToken => $composableBuilder(
    column: $table.colorToken,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get areaId => $composableBuilder(
    column: $table.areaId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get habitType => $composableBuilder(
    column: $table.habitType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get scheduleType => $composableBuilder(
    column: $table.scheduleType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get targetPerWeek => $composableBuilder(
    column: $table.targetPerWeek,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get weekdaysMask => $composableBuilder(
    column: $table.weekdaysMask,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get intervalDays => $composableBuilder(
    column: $table.intervalDays,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get anchorDate => $composableBuilder(
    column: $table.anchorDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get timeOfDay => $composableBuilder(
    column: $table.timeOfDay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get targetValue => $composableBuilder(
    column: $table.targetValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get stepValue => $composableBuilder(
    column: $table.stepValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get unit => $composableBuilder(
    column: $table.unit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reminderTime => $composableBuilder(
    column: $table.reminderTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get reminderWeekdaysMask => $composableBuilder(
    column: $table.reminderWeekdaysMask,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reminderDate => $composableBuilder(
    column: $table.reminderDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get courseStartDate => $composableBuilder(
    column: $table.courseStartDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get courseDurationDays => $composableBuilder(
    column: $table.courseDurationDays,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isArchived => $composableBuilder(
    column: $table.isArchived,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$HabitsTableOrderingComposer
    extends Composer<_$AppDatabase, $HabitsTable> {
  $$HabitsTableOrderingComposer({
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

  ColumnOrderings<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get colorToken => $composableBuilder(
    column: $table.colorToken,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get areaId => $composableBuilder(
    column: $table.areaId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get habitType => $composableBuilder(
    column: $table.habitType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get scheduleType => $composableBuilder(
    column: $table.scheduleType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get targetPerWeek => $composableBuilder(
    column: $table.targetPerWeek,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get weekdaysMask => $composableBuilder(
    column: $table.weekdaysMask,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get intervalDays => $composableBuilder(
    column: $table.intervalDays,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get anchorDate => $composableBuilder(
    column: $table.anchorDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get timeOfDay => $composableBuilder(
    column: $table.timeOfDay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get targetValue => $composableBuilder(
    column: $table.targetValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get stepValue => $composableBuilder(
    column: $table.stepValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get unit => $composableBuilder(
    column: $table.unit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reminderTime => $composableBuilder(
    column: $table.reminderTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get reminderWeekdaysMask => $composableBuilder(
    column: $table.reminderWeekdaysMask,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reminderDate => $composableBuilder(
    column: $table.reminderDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get courseStartDate => $composableBuilder(
    column: $table.courseStartDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get courseDurationDays => $composableBuilder(
    column: $table.courseDurationDays,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isArchived => $composableBuilder(
    column: $table.isArchived,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$HabitsTableAnnotationComposer
    extends Composer<_$AppDatabase, $HabitsTable> {
  $$HabitsTableAnnotationComposer({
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

  GeneratedColumn<String> get icon =>
      $composableBuilder(column: $table.icon, builder: (column) => column);

  GeneratedColumn<String> get colorToken => $composableBuilder(
    column: $table.colorToken,
    builder: (column) => column,
  );

  GeneratedColumn<String> get areaId =>
      $composableBuilder(column: $table.areaId, builder: (column) => column);

  GeneratedColumn<String> get habitType =>
      $composableBuilder(column: $table.habitType, builder: (column) => column);

  GeneratedColumn<String> get scheduleType => $composableBuilder(
    column: $table.scheduleType,
    builder: (column) => column,
  );

  GeneratedColumn<int> get targetPerWeek => $composableBuilder(
    column: $table.targetPerWeek,
    builder: (column) => column,
  );

  GeneratedColumn<int> get weekdaysMask => $composableBuilder(
    column: $table.weekdaysMask,
    builder: (column) => column,
  );

  GeneratedColumn<int> get intervalDays => $composableBuilder(
    column: $table.intervalDays,
    builder: (column) => column,
  );

  GeneratedColumn<String> get anchorDate => $composableBuilder(
    column: $table.anchorDate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get timeOfDay =>
      $composableBuilder(column: $table.timeOfDay, builder: (column) => column);

  GeneratedColumn<double> get targetValue => $composableBuilder(
    column: $table.targetValue,
    builder: (column) => column,
  );

  GeneratedColumn<double> get stepValue =>
      $composableBuilder(column: $table.stepValue, builder: (column) => column);

  GeneratedColumn<String> get unit =>
      $composableBuilder(column: $table.unit, builder: (column) => column);

  GeneratedColumn<String> get reminderTime => $composableBuilder(
    column: $table.reminderTime,
    builder: (column) => column,
  );

  GeneratedColumn<int> get reminderWeekdaysMask => $composableBuilder(
    column: $table.reminderWeekdaysMask,
    builder: (column) => column,
  );

  GeneratedColumn<String> get reminderDate => $composableBuilder(
    column: $table.reminderDate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get courseStartDate => $composableBuilder(
    column: $table.courseStartDate,
    builder: (column) => column,
  );

  GeneratedColumn<int> get courseDurationDays => $composableBuilder(
    column: $table.courseDurationDays,
    builder: (column) => column,
  );

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<bool> get isArchived => $composableBuilder(
    column: $table.isArchived,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);
}

class $$HabitsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $HabitsTable,
          Habit,
          $$HabitsTableFilterComposer,
          $$HabitsTableOrderingComposer,
          $$HabitsTableAnnotationComposer,
          $$HabitsTableCreateCompanionBuilder,
          $$HabitsTableUpdateCompanionBuilder,
          (Habit, BaseReferences<_$AppDatabase, $HabitsTable, Habit>),
          Habit,
          PrefetchHooks Function()
        > {
  $$HabitsTableTableManager(_$AppDatabase db, $HabitsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$HabitsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$HabitsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$HabitsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> icon = const Value.absent(),
                Value<String> colorToken = const Value.absent(),
                Value<String?> areaId = const Value.absent(),
                Value<String> habitType = const Value.absent(),
                Value<String> scheduleType = const Value.absent(),
                Value<int?> targetPerWeek = const Value.absent(),
                Value<int?> weekdaysMask = const Value.absent(),
                Value<int?> intervalDays = const Value.absent(),
                Value<String> anchorDate = const Value.absent(),
                Value<String> timeOfDay = const Value.absent(),
                Value<double?> targetValue = const Value.absent(),
                Value<double?> stepValue = const Value.absent(),
                Value<String?> unit = const Value.absent(),
                Value<String?> reminderTime = const Value.absent(),
                Value<int?> reminderWeekdaysMask = const Value.absent(),
                Value<String?> reminderDate = const Value.absent(),
                Value<String?> courseStartDate = const Value.absent(),
                Value<int?> courseDurationDays = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<String> sortOrder = const Value.absent(),
                Value<bool> isArchived = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => HabitsCompanion(
                id: id,
                name: name,
                icon: icon,
                colorToken: colorToken,
                areaId: areaId,
                habitType: habitType,
                scheduleType: scheduleType,
                targetPerWeek: targetPerWeek,
                weekdaysMask: weekdaysMask,
                intervalDays: intervalDays,
                anchorDate: anchorDate,
                timeOfDay: timeOfDay,
                targetValue: targetValue,
                stepValue: stepValue,
                unit: unit,
                reminderTime: reminderTime,
                reminderWeekdaysMask: reminderWeekdaysMask,
                reminderDate: reminderDate,
                courseStartDate: courseStartDate,
                courseDurationDays: courseDurationDays,
                description: description,
                sortOrder: sortOrder,
                isArchived: isArchived,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                Value<String> icon = const Value.absent(),
                Value<String> colorToken = const Value.absent(),
                Value<String?> areaId = const Value.absent(),
                Value<String> habitType = const Value.absent(),
                Value<String> scheduleType = const Value.absent(),
                Value<int?> targetPerWeek = const Value.absent(),
                Value<int?> weekdaysMask = const Value.absent(),
                Value<int?> intervalDays = const Value.absent(),
                required String anchorDate,
                Value<String> timeOfDay = const Value.absent(),
                Value<double?> targetValue = const Value.absent(),
                Value<double?> stepValue = const Value.absent(),
                Value<String?> unit = const Value.absent(),
                Value<String?> reminderTime = const Value.absent(),
                Value<int?> reminderWeekdaysMask = const Value.absent(),
                Value<String?> reminderDate = const Value.absent(),
                Value<String?> courseStartDate = const Value.absent(),
                Value<int?> courseDurationDays = const Value.absent(),
                Value<String?> description = const Value.absent(),
                required String sortOrder,
                Value<bool> isArchived = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => HabitsCompanion.insert(
                id: id,
                name: name,
                icon: icon,
                colorToken: colorToken,
                areaId: areaId,
                habitType: habitType,
                scheduleType: scheduleType,
                targetPerWeek: targetPerWeek,
                weekdaysMask: weekdaysMask,
                intervalDays: intervalDays,
                anchorDate: anchorDate,
                timeOfDay: timeOfDay,
                targetValue: targetValue,
                stepValue: stepValue,
                unit: unit,
                reminderTime: reminderTime,
                reminderWeekdaysMask: reminderWeekdaysMask,
                reminderDate: reminderDate,
                courseStartDate: courseStartDate,
                courseDurationDays: courseDurationDays,
                description: description,
                sortOrder: sortOrder,
                isArchived: isArchived,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$HabitsTable, Habit>(table),
                  BaseReferences<_$AppDatabase, $HabitsTable, Habit>(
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

typedef $$HabitsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $HabitsTable,
      Habit,
      $$HabitsTableFilterComposer,
      $$HabitsTableOrderingComposer,
      $$HabitsTableAnnotationComposer,
      $$HabitsTableCreateCompanionBuilder,
      $$HabitsTableUpdateCompanionBuilder,
      (Habit, BaseReferences<_$AppDatabase, $HabitsTable, Habit>),
      Habit,
      PrefetchHooks Function()
    >;
typedef $$HabitLogsTableCreateCompanionBuilder = HabitLogsCompanion Function({
  required String id,
  required String habitId,
  required String dateKey,
  required String status,
  Value<double> value,
  required int updatedAt,
  Value<int?> deletedAt,
  Value<int> rowid,
});
typedef $$HabitLogsTableUpdateCompanionBuilder = HabitLogsCompanion Function({
  Value<String> id,
  Value<String> habitId,
  Value<String> dateKey,
  Value<String> status,
  Value<double> value,
  Value<int> updatedAt,
  Value<int?> deletedAt,
  Value<int> rowid,
});

class $$HabitLogsTableFilterComposer
    extends Composer<_$AppDatabase, $HabitLogsTable> {
  $$HabitLogsTableFilterComposer({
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

  ColumnFilters<String> get habitId => $composableBuilder(
    column: $table.habitId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dateKey => $composableBuilder(
    column: $table.dateKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$HabitLogsTableOrderingComposer
    extends Composer<_$AppDatabase, $HabitLogsTable> {
  $$HabitLogsTableOrderingComposer({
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

  ColumnOrderings<String> get habitId => $composableBuilder(
    column: $table.habitId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dateKey => $composableBuilder(
    column: $table.dateKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$HabitLogsTableAnnotationComposer
    extends Composer<_$AppDatabase, $HabitLogsTable> {
  $$HabitLogsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get habitId =>
      $composableBuilder(column: $table.habitId, builder: (column) => column);

  GeneratedColumn<String> get dateKey =>
      $composableBuilder(column: $table.dateKey, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<double> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);
}

class $$HabitLogsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $HabitLogsTable,
          HabitLog,
          $$HabitLogsTableFilterComposer,
          $$HabitLogsTableOrderingComposer,
          $$HabitLogsTableAnnotationComposer,
          $$HabitLogsTableCreateCompanionBuilder,
          $$HabitLogsTableUpdateCompanionBuilder,
          (HabitLog, BaseReferences<_$AppDatabase, $HabitLogsTable, HabitLog>),
          HabitLog,
          PrefetchHooks Function()
        > {
  $$HabitLogsTableTableManager(_$AppDatabase db, $HabitLogsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$HabitLogsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$HabitLogsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$HabitLogsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> habitId = const Value.absent(),
                Value<String> dateKey = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<double> value = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => HabitLogsCompanion(
                id: id,
                habitId: habitId,
                dateKey: dateKey,
                status: status,
                value: value,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String habitId,
                required String dateKey,
                required String status,
                Value<double> value = const Value.absent(),
                required int updatedAt,
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => HabitLogsCompanion.insert(
                id: id,
                habitId: habitId,
                dateKey: dateKey,
                status: status,
                value: value,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$HabitLogsTable, HabitLog>(table),
                  BaseReferences<_$AppDatabase, $HabitLogsTable, HabitLog>(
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

typedef $$HabitLogsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $HabitLogsTable,
      HabitLog,
      $$HabitLogsTableFilterComposer,
      $$HabitLogsTableOrderingComposer,
      $$HabitLogsTableAnnotationComposer,
      $$HabitLogsTableCreateCompanionBuilder,
      $$HabitLogsTableUpdateCompanionBuilder,
      (HabitLog, BaseReferences<_$AppDatabase, $HabitLogsTable, HabitLog>),
      HabitLog,
      PrefetchHooks Function()
    >;
typedef $$GoalsTableCreateCompanionBuilder = GoalsCompanion Function({
  required String id,
  required String title,
  Value<String?> descriptionMd,
  Value<String?> areaId,
  Value<String> horizon,
  required String periodKey,
  Value<String?> startDate,
  Value<String?> targetDate,
  Value<String> status,
  Value<String> progressMode,
  Value<double> targetValue,
  Value<double> currentValue,
  Value<String?> unit,
  Value<String> colorToken,
  required String sortOrder,
  required int createdAt,
  required int updatedAt,
  Value<int?> deletedAt,
  Value<int> rowid,
});
typedef $$GoalsTableUpdateCompanionBuilder = GoalsCompanion Function({
  Value<String> id,
  Value<String> title,
  Value<String?> descriptionMd,
  Value<String?> areaId,
  Value<String> horizon,
  Value<String> periodKey,
  Value<String?> startDate,
  Value<String?> targetDate,
  Value<String> status,
  Value<String> progressMode,
  Value<double> targetValue,
  Value<double> currentValue,
  Value<String?> unit,
  Value<String> colorToken,
  Value<String> sortOrder,
  Value<int> createdAt,
  Value<int> updatedAt,
  Value<int?> deletedAt,
  Value<int> rowid,
});

class $$GoalsTableFilterComposer extends Composer<_$AppDatabase, $GoalsTable> {
  $$GoalsTableFilterComposer({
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

  ColumnFilters<String> get descriptionMd => $composableBuilder(
    column: $table.descriptionMd,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get areaId => $composableBuilder(
    column: $table.areaId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get horizon => $composableBuilder(
    column: $table.horizon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get periodKey => $composableBuilder(
    column: $table.periodKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get startDate => $composableBuilder(
    column: $table.startDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get targetDate => $composableBuilder(
    column: $table.targetDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get progressMode => $composableBuilder(
    column: $table.progressMode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get targetValue => $composableBuilder(
    column: $table.targetValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get currentValue => $composableBuilder(
    column: $table.currentValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get unit => $composableBuilder(
    column: $table.unit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get colorToken => $composableBuilder(
    column: $table.colorToken,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$GoalsTableOrderingComposer
    extends Composer<_$AppDatabase, $GoalsTable> {
  $$GoalsTableOrderingComposer({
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

  ColumnOrderings<String> get descriptionMd => $composableBuilder(
    column: $table.descriptionMd,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get areaId => $composableBuilder(
    column: $table.areaId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get horizon => $composableBuilder(
    column: $table.horizon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get periodKey => $composableBuilder(
    column: $table.periodKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get startDate => $composableBuilder(
    column: $table.startDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get targetDate => $composableBuilder(
    column: $table.targetDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get progressMode => $composableBuilder(
    column: $table.progressMode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get targetValue => $composableBuilder(
    column: $table.targetValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get currentValue => $composableBuilder(
    column: $table.currentValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get unit => $composableBuilder(
    column: $table.unit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get colorToken => $composableBuilder(
    column: $table.colorToken,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$GoalsTableAnnotationComposer
    extends Composer<_$AppDatabase, $GoalsTable> {
  $$GoalsTableAnnotationComposer({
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

  GeneratedColumn<String> get descriptionMd => $composableBuilder(
    column: $table.descriptionMd,
    builder: (column) => column,
  );

  GeneratedColumn<String> get areaId =>
      $composableBuilder(column: $table.areaId, builder: (column) => column);

  GeneratedColumn<String> get horizon =>
      $composableBuilder(column: $table.horizon, builder: (column) => column);

  GeneratedColumn<String> get periodKey =>
      $composableBuilder(column: $table.periodKey, builder: (column) => column);

  GeneratedColumn<String> get startDate =>
      $composableBuilder(column: $table.startDate, builder: (column) => column);

  GeneratedColumn<String> get targetDate => $composableBuilder(
    column: $table.targetDate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get progressMode => $composableBuilder(
    column: $table.progressMode,
    builder: (column) => column,
  );

  GeneratedColumn<double> get targetValue => $composableBuilder(
    column: $table.targetValue,
    builder: (column) => column,
  );

  GeneratedColumn<double> get currentValue => $composableBuilder(
    column: $table.currentValue,
    builder: (column) => column,
  );

  GeneratedColumn<String> get unit =>
      $composableBuilder(column: $table.unit, builder: (column) => column);

  GeneratedColumn<String> get colorToken => $composableBuilder(
    column: $table.colorToken,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);
}

class $$GoalsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $GoalsTable,
          Goal,
          $$GoalsTableFilterComposer,
          $$GoalsTableOrderingComposer,
          $$GoalsTableAnnotationComposer,
          $$GoalsTableCreateCompanionBuilder,
          $$GoalsTableUpdateCompanionBuilder,
          (Goal, BaseReferences<_$AppDatabase, $GoalsTable, Goal>),
          Goal,
          PrefetchHooks Function()
        > {
  $$GoalsTableTableManager(_$AppDatabase db, $GoalsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$GoalsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$GoalsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$GoalsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String?> descriptionMd = const Value.absent(),
                Value<String?> areaId = const Value.absent(),
                Value<String> horizon = const Value.absent(),
                Value<String> periodKey = const Value.absent(),
                Value<String?> startDate = const Value.absent(),
                Value<String?> targetDate = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> progressMode = const Value.absent(),
                Value<double> targetValue = const Value.absent(),
                Value<double> currentValue = const Value.absent(),
                Value<String?> unit = const Value.absent(),
                Value<String> colorToken = const Value.absent(),
                Value<String> sortOrder = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => GoalsCompanion(
                id: id,
                title: title,
                descriptionMd: descriptionMd,
                areaId: areaId,
                horizon: horizon,
                periodKey: periodKey,
                startDate: startDate,
                targetDate: targetDate,
                status: status,
                progressMode: progressMode,
                targetValue: targetValue,
                currentValue: currentValue,
                unit: unit,
                colorToken: colorToken,
                sortOrder: sortOrder,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String title,
                Value<String?> descriptionMd = const Value.absent(),
                Value<String?> areaId = const Value.absent(),
                Value<String> horizon = const Value.absent(),
                required String periodKey,
                Value<String?> startDate = const Value.absent(),
                Value<String?> targetDate = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> progressMode = const Value.absent(),
                Value<double> targetValue = const Value.absent(),
                Value<double> currentValue = const Value.absent(),
                Value<String?> unit = const Value.absent(),
                Value<String> colorToken = const Value.absent(),
                required String sortOrder,
                required int createdAt,
                required int updatedAt,
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => GoalsCompanion.insert(
                id: id,
                title: title,
                descriptionMd: descriptionMd,
                areaId: areaId,
                horizon: horizon,
                periodKey: periodKey,
                startDate: startDate,
                targetDate: targetDate,
                status: status,
                progressMode: progressMode,
                targetValue: targetValue,
                currentValue: currentValue,
                unit: unit,
                colorToken: colorToken,
                sortOrder: sortOrder,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$GoalsTable, Goal>(table),
                  BaseReferences<_$AppDatabase, $GoalsTable, Goal>(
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

typedef $$GoalsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $GoalsTable,
      Goal,
      $$GoalsTableFilterComposer,
      $$GoalsTableOrderingComposer,
      $$GoalsTableAnnotationComposer,
      $$GoalsTableCreateCompanionBuilder,
      $$GoalsTableUpdateCompanionBuilder,
      (Goal, BaseReferences<_$AppDatabase, $GoalsTable, Goal>),
      Goal,
      PrefetchHooks Function()
    >;
typedef $$ReviewsTableCreateCompanionBuilder = ReviewsCompanion Function({
  required String id,
  required String reviewType,
  required String periodKey,
  required String periodStart,
  required String periodEnd,
  Value<String> winsMd,
  Value<String> challengesMd,
  Value<String> lessonsMd,
  Value<String> nextFocusMd,
  Value<int?> rating,
  Value<String> status,
  Value<int?> completedAt,
  required int createdAt,
  required int updatedAt,
  Value<int?> deletedAt,
  Value<int> rowid,
});
typedef $$ReviewsTableUpdateCompanionBuilder = ReviewsCompanion Function({
  Value<String> id,
  Value<String> reviewType,
  Value<String> periodKey,
  Value<String> periodStart,
  Value<String> periodEnd,
  Value<String> winsMd,
  Value<String> challengesMd,
  Value<String> lessonsMd,
  Value<String> nextFocusMd,
  Value<int?> rating,
  Value<String> status,
  Value<int?> completedAt,
  Value<int> createdAt,
  Value<int> updatedAt,
  Value<int?> deletedAt,
  Value<int> rowid,
});

class $$ReviewsTableFilterComposer
    extends Composer<_$AppDatabase, $ReviewsTable> {
  $$ReviewsTableFilterComposer({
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

  ColumnFilters<String> get reviewType => $composableBuilder(
    column: $table.reviewType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get periodKey => $composableBuilder(
    column: $table.periodKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get periodStart => $composableBuilder(
    column: $table.periodStart,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get periodEnd => $composableBuilder(
    column: $table.periodEnd,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get winsMd => $composableBuilder(
    column: $table.winsMd,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get challengesMd => $composableBuilder(
    column: $table.challengesMd,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lessonsMd => $composableBuilder(
    column: $table.lessonsMd,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nextFocusMd => $composableBuilder(
    column: $table.nextFocusMd,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get rating => $composableBuilder(
    column: $table.rating,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ReviewsTableOrderingComposer
    extends Composer<_$AppDatabase, $ReviewsTable> {
  $$ReviewsTableOrderingComposer({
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

  ColumnOrderings<String> get reviewType => $composableBuilder(
    column: $table.reviewType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get periodKey => $composableBuilder(
    column: $table.periodKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get periodStart => $composableBuilder(
    column: $table.periodStart,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get periodEnd => $composableBuilder(
    column: $table.periodEnd,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get winsMd => $composableBuilder(
    column: $table.winsMd,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get challengesMd => $composableBuilder(
    column: $table.challengesMd,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lessonsMd => $composableBuilder(
    column: $table.lessonsMd,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nextFocusMd => $composableBuilder(
    column: $table.nextFocusMd,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get rating => $composableBuilder(
    column: $table.rating,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ReviewsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ReviewsTable> {
  $$ReviewsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get reviewType => $composableBuilder(
    column: $table.reviewType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get periodKey =>
      $composableBuilder(column: $table.periodKey, builder: (column) => column);

  GeneratedColumn<String> get periodStart => $composableBuilder(
    column: $table.periodStart,
    builder: (column) => column,
  );

  GeneratedColumn<String> get periodEnd =>
      $composableBuilder(column: $table.periodEnd, builder: (column) => column);

  GeneratedColumn<String> get winsMd =>
      $composableBuilder(column: $table.winsMd, builder: (column) => column);

  GeneratedColumn<String> get challengesMd => $composableBuilder(
    column: $table.challengesMd,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lessonsMd =>
      $composableBuilder(column: $table.lessonsMd, builder: (column) => column);

  GeneratedColumn<String> get nextFocusMd => $composableBuilder(
    column: $table.nextFocusMd,
    builder: (column) => column,
  );

  GeneratedColumn<int> get rating =>
      $composableBuilder(column: $table.rating, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);
}

class $$ReviewsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ReviewsTable,
          Review,
          $$ReviewsTableFilterComposer,
          $$ReviewsTableOrderingComposer,
          $$ReviewsTableAnnotationComposer,
          $$ReviewsTableCreateCompanionBuilder,
          $$ReviewsTableUpdateCompanionBuilder,
          (Review, BaseReferences<_$AppDatabase, $ReviewsTable, Review>),
          Review,
          PrefetchHooks Function()
        > {
  $$ReviewsTableTableManager(_$AppDatabase db, $ReviewsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReviewsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReviewsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ReviewsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> reviewType = const Value.absent(),
                Value<String> periodKey = const Value.absent(),
                Value<String> periodStart = const Value.absent(),
                Value<String> periodEnd = const Value.absent(),
                Value<String> winsMd = const Value.absent(),
                Value<String> challengesMd = const Value.absent(),
                Value<String> lessonsMd = const Value.absent(),
                Value<String> nextFocusMd = const Value.absent(),
                Value<int?> rating = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int?> completedAt = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReviewsCompanion(
                id: id,
                reviewType: reviewType,
                periodKey: periodKey,
                periodStart: periodStart,
                periodEnd: periodEnd,
                winsMd: winsMd,
                challengesMd: challengesMd,
                lessonsMd: lessonsMd,
                nextFocusMd: nextFocusMd,
                rating: rating,
                status: status,
                completedAt: completedAt,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String reviewType,
                required String periodKey,
                required String periodStart,
                required String periodEnd,
                Value<String> winsMd = const Value.absent(),
                Value<String> challengesMd = const Value.absent(),
                Value<String> lessonsMd = const Value.absent(),
                Value<String> nextFocusMd = const Value.absent(),
                Value<int?> rating = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int?> completedAt = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReviewsCompanion.insert(
                id: id,
                reviewType: reviewType,
                periodKey: periodKey,
                periodStart: periodStart,
                periodEnd: periodEnd,
                winsMd: winsMd,
                challengesMd: challengesMd,
                lessonsMd: lessonsMd,
                nextFocusMd: nextFocusMd,
                rating: rating,
                status: status,
                completedAt: completedAt,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ReviewsTable, Review>(table),
                  BaseReferences<_$AppDatabase, $ReviewsTable, Review>(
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

typedef $$ReviewsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ReviewsTable,
      Review,
      $$ReviewsTableFilterComposer,
      $$ReviewsTableOrderingComposer,
      $$ReviewsTableAnnotationComposer,
      $$ReviewsTableCreateCompanionBuilder,
      $$ReviewsTableUpdateCompanionBuilder,
      (Review, BaseReferences<_$AppDatabase, $ReviewsTable, Review>),
      Review,
      PrefetchHooks Function()
    >;
typedef $$HealthDailyLogsTableCreateCompanionBuilder =
    HealthDailyLogsCompanion Function({
      required String dateKey,
      Value<double?> sleepHours,
      Value<int?> sleepQuality,
      Value<int?> mood,
      Value<int?> energy,
      Value<double?> weightKg,
      Value<bool> workoutFlag,
      Value<String?> workoutType,
      Value<String?> notesMd,
      required int createdAt,
      required int updatedAt,
      Value<int?> deletedAt,
      Value<int> rowid,
    });
typedef $$HealthDailyLogsTableUpdateCompanionBuilder =
    HealthDailyLogsCompanion Function({
      Value<String> dateKey,
      Value<double?> sleepHours,
      Value<int?> sleepQuality,
      Value<int?> mood,
      Value<int?> energy,
      Value<double?> weightKg,
      Value<bool> workoutFlag,
      Value<String?> workoutType,
      Value<String?> notesMd,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int?> deletedAt,
      Value<int> rowid,
    });

class $$HealthDailyLogsTableFilterComposer
    extends Composer<_$AppDatabase, $HealthDailyLogsTable> {
  $$HealthDailyLogsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get dateKey => $composableBuilder(
    column: $table.dateKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get sleepHours => $composableBuilder(
    column: $table.sleepHours,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sleepQuality => $composableBuilder(
    column: $table.sleepQuality,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get mood => $composableBuilder(
    column: $table.mood,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get energy => $composableBuilder(
    column: $table.energy,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get weightKg => $composableBuilder(
    column: $table.weightKg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get workoutFlag => $composableBuilder(
    column: $table.workoutFlag,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get workoutType => $composableBuilder(
    column: $table.workoutType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notesMd => $composableBuilder(
    column: $table.notesMd,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$HealthDailyLogsTableOrderingComposer
    extends Composer<_$AppDatabase, $HealthDailyLogsTable> {
  $$HealthDailyLogsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get dateKey => $composableBuilder(
    column: $table.dateKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get sleepHours => $composableBuilder(
    column: $table.sleepHours,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sleepQuality => $composableBuilder(
    column: $table.sleepQuality,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get mood => $composableBuilder(
    column: $table.mood,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get energy => $composableBuilder(
    column: $table.energy,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get weightKg => $composableBuilder(
    column: $table.weightKg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get workoutFlag => $composableBuilder(
    column: $table.workoutFlag,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get workoutType => $composableBuilder(
    column: $table.workoutType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notesMd => $composableBuilder(
    column: $table.notesMd,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$HealthDailyLogsTableAnnotationComposer
    extends Composer<_$AppDatabase, $HealthDailyLogsTable> {
  $$HealthDailyLogsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get dateKey =>
      $composableBuilder(column: $table.dateKey, builder: (column) => column);

  GeneratedColumn<double> get sleepHours => $composableBuilder(
    column: $table.sleepHours,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sleepQuality => $composableBuilder(
    column: $table.sleepQuality,
    builder: (column) => column,
  );

  GeneratedColumn<int> get mood =>
      $composableBuilder(column: $table.mood, builder: (column) => column);

  GeneratedColumn<int> get energy =>
      $composableBuilder(column: $table.energy, builder: (column) => column);

  GeneratedColumn<double> get weightKg =>
      $composableBuilder(column: $table.weightKg, builder: (column) => column);

  GeneratedColumn<bool> get workoutFlag => $composableBuilder(
    column: $table.workoutFlag,
    builder: (column) => column,
  );

  GeneratedColumn<String> get workoutType => $composableBuilder(
    column: $table.workoutType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get notesMd =>
      $composableBuilder(column: $table.notesMd, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);
}

class $$HealthDailyLogsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $HealthDailyLogsTable,
          HealthDailyLog,
          $$HealthDailyLogsTableFilterComposer,
          $$HealthDailyLogsTableOrderingComposer,
          $$HealthDailyLogsTableAnnotationComposer,
          $$HealthDailyLogsTableCreateCompanionBuilder,
          $$HealthDailyLogsTableUpdateCompanionBuilder,
          (
            HealthDailyLog,
            BaseReferences<
              _$AppDatabase,
              $HealthDailyLogsTable,
              HealthDailyLog
            >,
          ),
          HealthDailyLog,
          PrefetchHooks Function()
        > {
  $$HealthDailyLogsTableTableManager(
    _$AppDatabase db,
    $HealthDailyLogsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$HealthDailyLogsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$HealthDailyLogsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$HealthDailyLogsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> dateKey = const Value.absent(),
                Value<double?> sleepHours = const Value.absent(),
                Value<int?> sleepQuality = const Value.absent(),
                Value<int?> mood = const Value.absent(),
                Value<int?> energy = const Value.absent(),
                Value<double?> weightKg = const Value.absent(),
                Value<bool> workoutFlag = const Value.absent(),
                Value<String?> workoutType = const Value.absent(),
                Value<String?> notesMd = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => HealthDailyLogsCompanion(
                dateKey: dateKey,
                sleepHours: sleepHours,
                sleepQuality: sleepQuality,
                mood: mood,
                energy: energy,
                weightKg: weightKg,
                workoutFlag: workoutFlag,
                workoutType: workoutType,
                notesMd: notesMd,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String dateKey,
                Value<double?> sleepHours = const Value.absent(),
                Value<int?> sleepQuality = const Value.absent(),
                Value<int?> mood = const Value.absent(),
                Value<int?> energy = const Value.absent(),
                Value<double?> weightKg = const Value.absent(),
                Value<bool> workoutFlag = const Value.absent(),
                Value<String?> workoutType = const Value.absent(),
                Value<String?> notesMd = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => HealthDailyLogsCompanion.insert(
                dateKey: dateKey,
                sleepHours: sleepHours,
                sleepQuality: sleepQuality,
                mood: mood,
                energy: energy,
                weightKg: weightKg,
                workoutFlag: workoutFlag,
                workoutType: workoutType,
                notesMd: notesMd,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$HealthDailyLogsTable, HealthDailyLog>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $HealthDailyLogsTable,
                    HealthDailyLog
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$HealthDailyLogsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $HealthDailyLogsTable,
      HealthDailyLog,
      $$HealthDailyLogsTableFilterComposer,
      $$HealthDailyLogsTableOrderingComposer,
      $$HealthDailyLogsTableAnnotationComposer,
      $$HealthDailyLogsTableCreateCompanionBuilder,
      $$HealthDailyLogsTableUpdateCompanionBuilder,
      (
        HealthDailyLog,
        BaseReferences<_$AppDatabase, $HealthDailyLogsTable, HealthDailyLog>,
      ),
      HealthDailyLog,
      PrefetchHooks Function()
    >;
typedef $$SyncCursorsTableCreateCompanionBuilder =
    SyncCursorsCompanion Function({
      required String filePath,
      Value<int> byteOffset,
      Value<int> lastModifiedMs,
      Value<int> rowid,
    });
typedef $$SyncCursorsTableUpdateCompanionBuilder =
    SyncCursorsCompanion Function({
      Value<String> filePath,
      Value<int> byteOffset,
      Value<int> lastModifiedMs,
      Value<int> rowid,
    });

class $$SyncCursorsTableFilterComposer
    extends Composer<_$AppDatabase, $SyncCursorsTable> {
  $$SyncCursorsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get filePath => $composableBuilder(
    column: $table.filePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get byteOffset => $composableBuilder(
    column: $table.byteOffset,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastModifiedMs => $composableBuilder(
    column: $table.lastModifiedMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncCursorsTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncCursorsTable> {
  $$SyncCursorsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get filePath => $composableBuilder(
    column: $table.filePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get byteOffset => $composableBuilder(
    column: $table.byteOffset,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastModifiedMs => $composableBuilder(
    column: $table.lastModifiedMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncCursorsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncCursorsTable> {
  $$SyncCursorsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get filePath =>
      $composableBuilder(column: $table.filePath, builder: (column) => column);

  GeneratedColumn<int> get byteOffset => $composableBuilder(
    column: $table.byteOffset,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastModifiedMs => $composableBuilder(
    column: $table.lastModifiedMs,
    builder: (column) => column,
  );
}

class $$SyncCursorsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncCursorsTable,
          SyncCursor,
          $$SyncCursorsTableFilterComposer,
          $$SyncCursorsTableOrderingComposer,
          $$SyncCursorsTableAnnotationComposer,
          $$SyncCursorsTableCreateCompanionBuilder,
          $$SyncCursorsTableUpdateCompanionBuilder,
          (
            SyncCursor,
            BaseReferences<_$AppDatabase, $SyncCursorsTable, SyncCursor>,
          ),
          SyncCursor,
          PrefetchHooks Function()
        > {
  $$SyncCursorsTableTableManager(_$AppDatabase db, $SyncCursorsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncCursorsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncCursorsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncCursorsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> filePath = const Value.absent(),
                Value<int> byteOffset = const Value.absent(),
                Value<int> lastModifiedMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncCursorsCompanion(
                filePath: filePath,
                byteOffset: byteOffset,
                lastModifiedMs: lastModifiedMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String filePath,
                Value<int> byteOffset = const Value.absent(),
                Value<int> lastModifiedMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncCursorsCompanion.insert(
                filePath: filePath,
                byteOffset: byteOffset,
                lastModifiedMs: lastModifiedMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncCursorsTable, SyncCursor>(table),
                  BaseReferences<_$AppDatabase, $SyncCursorsTable, SyncCursor>(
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

typedef $$SyncCursorsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncCursorsTable,
      SyncCursor,
      $$SyncCursorsTableFilterComposer,
      $$SyncCursorsTableOrderingComposer,
      $$SyncCursorsTableAnnotationComposer,
      $$SyncCursorsTableCreateCompanionBuilder,
      $$SyncCursorsTableUpdateCompanionBuilder,
      (
        SyncCursor,
        BaseReferences<_$AppDatabase, $SyncCursorsTable, SyncCursor>,
      ),
      SyncCursor,
      PrefetchHooks Function()
    >;
typedef $$AppliedEventsTableCreateCompanionBuilder =
    AppliedEventsCompanion Function({
      required String eventId,
      required int appliedAt,
      Value<int> rowid,
    });
typedef $$AppliedEventsTableUpdateCompanionBuilder =
    AppliedEventsCompanion Function({
      Value<String> eventId,
      Value<int> appliedAt,
      Value<int> rowid,
    });

class $$AppliedEventsTableFilterComposer
    extends Composer<_$AppDatabase, $AppliedEventsTable> {
  $$AppliedEventsTableFilterComposer({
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

  ColumnFilters<int> get appliedAt => $composableBuilder(
    column: $table.appliedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AppliedEventsTableOrderingComposer
    extends Composer<_$AppDatabase, $AppliedEventsTable> {
  $$AppliedEventsTableOrderingComposer({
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

  ColumnOrderings<int> get appliedAt => $composableBuilder(
    column: $table.appliedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AppliedEventsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AppliedEventsTable> {
  $$AppliedEventsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get eventId =>
      $composableBuilder(column: $table.eventId, builder: (column) => column);

  GeneratedColumn<int> get appliedAt =>
      $composableBuilder(column: $table.appliedAt, builder: (column) => column);
}

class $$AppliedEventsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AppliedEventsTable,
          AppliedEvent,
          $$AppliedEventsTableFilterComposer,
          $$AppliedEventsTableOrderingComposer,
          $$AppliedEventsTableAnnotationComposer,
          $$AppliedEventsTableCreateCompanionBuilder,
          $$AppliedEventsTableUpdateCompanionBuilder,
          (
            AppliedEvent,
            BaseReferences<_$AppDatabase, $AppliedEventsTable, AppliedEvent>,
          ),
          AppliedEvent,
          PrefetchHooks Function()
        > {
  $$AppliedEventsTableTableManager(_$AppDatabase db, $AppliedEventsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AppliedEventsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AppliedEventsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AppliedEventsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> eventId = const Value.absent(),
                Value<int> appliedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AppliedEventsCompanion(
                eventId: eventId,
                appliedAt: appliedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String eventId,
                required int appliedAt,
                Value<int> rowid = const Value.absent(),
              }) => AppliedEventsCompanion.insert(
                eventId: eventId,
                appliedAt: appliedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AppliedEventsTable, AppliedEvent>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $AppliedEventsTable,
                    AppliedEvent
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AppliedEventsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AppliedEventsTable,
      AppliedEvent,
      $$AppliedEventsTableFilterComposer,
      $$AppliedEventsTableOrderingComposer,
      $$AppliedEventsTableAnnotationComposer,
      $$AppliedEventsTableCreateCompanionBuilder,
      $$AppliedEventsTableUpdateCompanionBuilder,
      (
        AppliedEvent,
        BaseReferences<_$AppDatabase, $AppliedEventsTable, AppliedEvent>,
      ),
      AppliedEvent,
      PrefetchHooks Function()
    >;
typedef $$FieldClocksTableCreateCompanionBuilder =
    FieldClocksCompanion Function({
      required String entityType,
      required String entityId,
      required String fieldName,
      required String hlc,
      Value<int> rowid,
    });
typedef $$FieldClocksTableUpdateCompanionBuilder =
    FieldClocksCompanion Function({
      Value<String> entityType,
      Value<String> entityId,
      Value<String> fieldName,
      Value<String> hlc,
      Value<int> rowid,
    });

class $$FieldClocksTableFilterComposer
    extends Composer<_$AppDatabase, $FieldClocksTable> {
  $$FieldClocksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fieldName => $composableBuilder(
    column: $table.fieldName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hlc => $composableBuilder(
    column: $table.hlc,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FieldClocksTableOrderingComposer
    extends Composer<_$AppDatabase, $FieldClocksTable> {
  $$FieldClocksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fieldName => $composableBuilder(
    column: $table.fieldName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hlc => $composableBuilder(
    column: $table.hlc,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FieldClocksTableAnnotationComposer
    extends Composer<_$AppDatabase, $FieldClocksTable> {
  $$FieldClocksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get entityId =>
      $composableBuilder(column: $table.entityId, builder: (column) => column);

  GeneratedColumn<String> get fieldName =>
      $composableBuilder(column: $table.fieldName, builder: (column) => column);

  GeneratedColumn<String> get hlc =>
      $composableBuilder(column: $table.hlc, builder: (column) => column);
}

class $$FieldClocksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FieldClocksTable,
          FieldClock,
          $$FieldClocksTableFilterComposer,
          $$FieldClocksTableOrderingComposer,
          $$FieldClocksTableAnnotationComposer,
          $$FieldClocksTableCreateCompanionBuilder,
          $$FieldClocksTableUpdateCompanionBuilder,
          (
            FieldClock,
            BaseReferences<_$AppDatabase, $FieldClocksTable, FieldClock>,
          ),
          FieldClock,
          PrefetchHooks Function()
        > {
  $$FieldClocksTableTableManager(_$AppDatabase db, $FieldClocksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FieldClocksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FieldClocksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FieldClocksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> entityType = const Value.absent(),
                Value<String> entityId = const Value.absent(),
                Value<String> fieldName = const Value.absent(),
                Value<String> hlc = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FieldClocksCompanion(
                entityType: entityType,
                entityId: entityId,
                fieldName: fieldName,
                hlc: hlc,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String entityType,
                required String entityId,
                required String fieldName,
                required String hlc,
                Value<int> rowid = const Value.absent(),
              }) => FieldClocksCompanion.insert(
                entityType: entityType,
                entityId: entityId,
                fieldName: fieldName,
                hlc: hlc,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FieldClocksTable, FieldClock>(table),
                  BaseReferences<_$AppDatabase, $FieldClocksTable, FieldClock>(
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

typedef $$FieldClocksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FieldClocksTable,
      FieldClock,
      $$FieldClocksTableFilterComposer,
      $$FieldClocksTableOrderingComposer,
      $$FieldClocksTableAnnotationComposer,
      $$FieldClocksTableCreateCompanionBuilder,
      $$FieldClocksTableUpdateCompanionBuilder,
      (
        FieldClock,
        BaseReferences<_$AppDatabase, $FieldClocksTable, FieldClock>,
      ),
      FieldClock,
      PrefetchHooks Function()
    >;
typedef $$ProjectMembersTableCreateCompanionBuilder =
    ProjectMembersCompanion Function({
      required String id,
      required String projectId,
      required String nickname,
      Value<bool> isOwner,
      Value<bool> canViewOthers,
      Value<bool> canCreate,
      Value<bool> canEdit,
      Value<bool> canDelete,
      Value<bool> canAssign,
      Value<bool> canManageSections,
      Value<int> inviteVersion,
      Value<bool> isRemoved,
      required int createdAt,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$ProjectMembersTableUpdateCompanionBuilder =
    ProjectMembersCompanion Function({
      Value<String> id,
      Value<String> projectId,
      Value<String> nickname,
      Value<bool> isOwner,
      Value<bool> canViewOthers,
      Value<bool> canCreate,
      Value<bool> canEdit,
      Value<bool> canDelete,
      Value<bool> canAssign,
      Value<bool> canManageSections,
      Value<int> inviteVersion,
      Value<bool> isRemoved,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$ProjectMembersTableFilterComposer
    extends Composer<_$AppDatabase, $ProjectMembersTable> {
  $$ProjectMembersTableFilterComposer({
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

  ColumnFilters<String> get projectId => $composableBuilder(
    column: $table.projectId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nickname => $composableBuilder(
    column: $table.nickname,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isOwner => $composableBuilder(
    column: $table.isOwner,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get canViewOthers => $composableBuilder(
    column: $table.canViewOthers,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get canCreate => $composableBuilder(
    column: $table.canCreate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get canEdit => $composableBuilder(
    column: $table.canEdit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get canDelete => $composableBuilder(
    column: $table.canDelete,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get canAssign => $composableBuilder(
    column: $table.canAssign,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get canManageSections => $composableBuilder(
    column: $table.canManageSections,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get inviteVersion => $composableBuilder(
    column: $table.inviteVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isRemoved => $composableBuilder(
    column: $table.isRemoved,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ProjectMembersTableOrderingComposer
    extends Composer<_$AppDatabase, $ProjectMembersTable> {
  $$ProjectMembersTableOrderingComposer({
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

  ColumnOrderings<String> get projectId => $composableBuilder(
    column: $table.projectId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nickname => $composableBuilder(
    column: $table.nickname,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isOwner => $composableBuilder(
    column: $table.isOwner,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get canViewOthers => $composableBuilder(
    column: $table.canViewOthers,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get canCreate => $composableBuilder(
    column: $table.canCreate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get canEdit => $composableBuilder(
    column: $table.canEdit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get canDelete => $composableBuilder(
    column: $table.canDelete,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get canAssign => $composableBuilder(
    column: $table.canAssign,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get canManageSections => $composableBuilder(
    column: $table.canManageSections,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get inviteVersion => $composableBuilder(
    column: $table.inviteVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isRemoved => $composableBuilder(
    column: $table.isRemoved,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ProjectMembersTableAnnotationComposer
    extends Composer<_$AppDatabase, $ProjectMembersTable> {
  $$ProjectMembersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get projectId =>
      $composableBuilder(column: $table.projectId, builder: (column) => column);

  GeneratedColumn<String> get nickname =>
      $composableBuilder(column: $table.nickname, builder: (column) => column);

  GeneratedColumn<bool> get isOwner =>
      $composableBuilder(column: $table.isOwner, builder: (column) => column);

  GeneratedColumn<bool> get canViewOthers => $composableBuilder(
    column: $table.canViewOthers,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get canCreate =>
      $composableBuilder(column: $table.canCreate, builder: (column) => column);

  GeneratedColumn<bool> get canEdit =>
      $composableBuilder(column: $table.canEdit, builder: (column) => column);

  GeneratedColumn<bool> get canDelete =>
      $composableBuilder(column: $table.canDelete, builder: (column) => column);

  GeneratedColumn<bool> get canAssign =>
      $composableBuilder(column: $table.canAssign, builder: (column) => column);

  GeneratedColumn<bool> get canManageSections => $composableBuilder(
    column: $table.canManageSections,
    builder: (column) => column,
  );

  GeneratedColumn<int> get inviteVersion => $composableBuilder(
    column: $table.inviteVersion,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isRemoved =>
      $composableBuilder(column: $table.isRemoved, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$ProjectMembersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ProjectMembersTable,
          ProjectMember,
          $$ProjectMembersTableFilterComposer,
          $$ProjectMembersTableOrderingComposer,
          $$ProjectMembersTableAnnotationComposer,
          $$ProjectMembersTableCreateCompanionBuilder,
          $$ProjectMembersTableUpdateCompanionBuilder,
          (
            ProjectMember,
            BaseReferences<_$AppDatabase, $ProjectMembersTable, ProjectMember>,
          ),
          ProjectMember,
          PrefetchHooks Function()
        > {
  $$ProjectMembersTableTableManager(
    _$AppDatabase db,
    $ProjectMembersTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ProjectMembersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ProjectMembersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ProjectMembersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> projectId = const Value.absent(),
                Value<String> nickname = const Value.absent(),
                Value<bool> isOwner = const Value.absent(),
                Value<bool> canViewOthers = const Value.absent(),
                Value<bool> canCreate = const Value.absent(),
                Value<bool> canEdit = const Value.absent(),
                Value<bool> canDelete = const Value.absent(),
                Value<bool> canAssign = const Value.absent(),
                Value<bool> canManageSections = const Value.absent(),
                Value<int> inviteVersion = const Value.absent(),
                Value<bool> isRemoved = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProjectMembersCompanion(
                id: id,
                projectId: projectId,
                nickname: nickname,
                isOwner: isOwner,
                canViewOthers: canViewOthers,
                canCreate: canCreate,
                canEdit: canEdit,
                canDelete: canDelete,
                canAssign: canAssign,
                canManageSections: canManageSections,
                inviteVersion: inviteVersion,
                isRemoved: isRemoved,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String projectId,
                required String nickname,
                Value<bool> isOwner = const Value.absent(),
                Value<bool> canViewOthers = const Value.absent(),
                Value<bool> canCreate = const Value.absent(),
                Value<bool> canEdit = const Value.absent(),
                Value<bool> canDelete = const Value.absent(),
                Value<bool> canAssign = const Value.absent(),
                Value<bool> canManageSections = const Value.absent(),
                Value<int> inviteVersion = const Value.absent(),
                Value<bool> isRemoved = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => ProjectMembersCompanion.insert(
                id: id,
                projectId: projectId,
                nickname: nickname,
                isOwner: isOwner,
                canViewOthers: canViewOthers,
                canCreate: canCreate,
                canEdit: canEdit,
                canDelete: canDelete,
                canAssign: canAssign,
                canManageSections: canManageSections,
                inviteVersion: inviteVersion,
                isRemoved: isRemoved,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ProjectMembersTable, ProjectMember>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $ProjectMembersTable,
                    ProjectMember
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ProjectMembersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ProjectMembersTable,
      ProjectMember,
      $$ProjectMembersTableFilterComposer,
      $$ProjectMembersTableOrderingComposer,
      $$ProjectMembersTableAnnotationComposer,
      $$ProjectMembersTableCreateCompanionBuilder,
      $$ProjectMembersTableUpdateCompanionBuilder,
      (
        ProjectMember,
        BaseReferences<_$AppDatabase, $ProjectMembersTable, ProjectMember>,
      ),
      ProjectMember,
      PrefetchHooks Function()
    >;
typedef $$ProjectWebDavConfigsTableCreateCompanionBuilder =
    ProjectWebDavConfigsCompanion Function({
      required String projectId,
      Value<String> preset,
      Value<String> url,
      Value<String> username,
      Value<String> password,
      required String remoteFolder,
      Value<String?> inviteSecret,
      Value<bool?> lastTestOk,
      Value<String?> lastTestMessage,
      Value<int?> lastTestedAt,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$ProjectWebDavConfigsTableUpdateCompanionBuilder =
    ProjectWebDavConfigsCompanion Function({
      Value<String> projectId,
      Value<String> preset,
      Value<String> url,
      Value<String> username,
      Value<String> password,
      Value<String> remoteFolder,
      Value<String?> inviteSecret,
      Value<bool?> lastTestOk,
      Value<String?> lastTestMessage,
      Value<int?> lastTestedAt,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$ProjectWebDavConfigsTableFilterComposer
    extends Composer<_$AppDatabase, $ProjectWebDavConfigsTable> {
  $$ProjectWebDavConfigsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get projectId => $composableBuilder(
    column: $table.projectId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get preset => $composableBuilder(
    column: $table.preset,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get username => $composableBuilder(
    column: $table.username,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get password => $composableBuilder(
    column: $table.password,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get remoteFolder => $composableBuilder(
    column: $table.remoteFolder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get inviteSecret => $composableBuilder(
    column: $table.inviteSecret,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get lastTestOk => $composableBuilder(
    column: $table.lastTestOk,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastTestMessage => $composableBuilder(
    column: $table.lastTestMessage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastTestedAt => $composableBuilder(
    column: $table.lastTestedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ProjectWebDavConfigsTableOrderingComposer
    extends Composer<_$AppDatabase, $ProjectWebDavConfigsTable> {
  $$ProjectWebDavConfigsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get projectId => $composableBuilder(
    column: $table.projectId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get preset => $composableBuilder(
    column: $table.preset,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get username => $composableBuilder(
    column: $table.username,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get password => $composableBuilder(
    column: $table.password,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get remoteFolder => $composableBuilder(
    column: $table.remoteFolder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get inviteSecret => $composableBuilder(
    column: $table.inviteSecret,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get lastTestOk => $composableBuilder(
    column: $table.lastTestOk,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastTestMessage => $composableBuilder(
    column: $table.lastTestMessage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastTestedAt => $composableBuilder(
    column: $table.lastTestedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ProjectWebDavConfigsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ProjectWebDavConfigsTable> {
  $$ProjectWebDavConfigsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get projectId =>
      $composableBuilder(column: $table.projectId, builder: (column) => column);

  GeneratedColumn<String> get preset =>
      $composableBuilder(column: $table.preset, builder: (column) => column);

  GeneratedColumn<String> get url =>
      $composableBuilder(column: $table.url, builder: (column) => column);

  GeneratedColumn<String> get username =>
      $composableBuilder(column: $table.username, builder: (column) => column);

  GeneratedColumn<String> get password =>
      $composableBuilder(column: $table.password, builder: (column) => column);

  GeneratedColumn<String> get remoteFolder => $composableBuilder(
    column: $table.remoteFolder,
    builder: (column) => column,
  );

  GeneratedColumn<String> get inviteSecret => $composableBuilder(
    column: $table.inviteSecret,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get lastTestOk => $composableBuilder(
    column: $table.lastTestOk,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastTestMessage => $composableBuilder(
    column: $table.lastTestMessage,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastTestedAt => $composableBuilder(
    column: $table.lastTestedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$ProjectWebDavConfigsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ProjectWebDavConfigsTable,
          ProjectWebDavConfig,
          $$ProjectWebDavConfigsTableFilterComposer,
          $$ProjectWebDavConfigsTableOrderingComposer,
          $$ProjectWebDavConfigsTableAnnotationComposer,
          $$ProjectWebDavConfigsTableCreateCompanionBuilder,
          $$ProjectWebDavConfigsTableUpdateCompanionBuilder,
          (
            ProjectWebDavConfig,
            BaseReferences<
              _$AppDatabase,
              $ProjectWebDavConfigsTable,
              ProjectWebDavConfig
            >,
          ),
          ProjectWebDavConfig,
          PrefetchHooks Function()
        > {
  $$ProjectWebDavConfigsTableTableManager(
    _$AppDatabase db,
    $ProjectWebDavConfigsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ProjectWebDavConfigsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ProjectWebDavConfigsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$ProjectWebDavConfigsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> projectId = const Value.absent(),
                Value<String> preset = const Value.absent(),
                Value<String> url = const Value.absent(),
                Value<String> username = const Value.absent(),
                Value<String> password = const Value.absent(),
                Value<String> remoteFolder = const Value.absent(),
                Value<String?> inviteSecret = const Value.absent(),
                Value<bool?> lastTestOk = const Value.absent(),
                Value<String?> lastTestMessage = const Value.absent(),
                Value<int?> lastTestedAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProjectWebDavConfigsCompanion(
                projectId: projectId,
                preset: preset,
                url: url,
                username: username,
                password: password,
                remoteFolder: remoteFolder,
                inviteSecret: inviteSecret,
                lastTestOk: lastTestOk,
                lastTestMessage: lastTestMessage,
                lastTestedAt: lastTestedAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String projectId,
                Value<String> preset = const Value.absent(),
                Value<String> url = const Value.absent(),
                Value<String> username = const Value.absent(),
                Value<String> password = const Value.absent(),
                required String remoteFolder,
                Value<String?> inviteSecret = const Value.absent(),
                Value<bool?> lastTestOk = const Value.absent(),
                Value<String?> lastTestMessage = const Value.absent(),
                Value<int?> lastTestedAt = const Value.absent(),
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => ProjectWebDavConfigsCompanion.insert(
                projectId: projectId,
                preset: preset,
                url: url,
                username: username,
                password: password,
                remoteFolder: remoteFolder,
                inviteSecret: inviteSecret,
                lastTestOk: lastTestOk,
                lastTestMessage: lastTestMessage,
                lastTestedAt: lastTestedAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ProjectWebDavConfigsTable, ProjectWebDavConfig>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $ProjectWebDavConfigsTable,
                    ProjectWebDavConfig
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ProjectWebDavConfigsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ProjectWebDavConfigsTable,
      ProjectWebDavConfig,
      $$ProjectWebDavConfigsTableFilterComposer,
      $$ProjectWebDavConfigsTableOrderingComposer,
      $$ProjectWebDavConfigsTableAnnotationComposer,
      $$ProjectWebDavConfigsTableCreateCompanionBuilder,
      $$ProjectWebDavConfigsTableUpdateCompanionBuilder,
      (
        ProjectWebDavConfig,
        BaseReferences<
          _$AppDatabase,
          $ProjectWebDavConfigsTable,
          ProjectWebDavConfig
        >,
      ),
      ProjectWebDavConfig,
      PrefetchHooks Function()
    >;
typedef $$ActivityLogsTableCreateCompanionBuilder =
    ActivityLogsCompanion Function({
      required String id,
      Value<String?> scopeProjectId,
      Value<String?> scopeAreaId,
      required String taskId,
      required String taskTitle,
      Value<String?> actorMemberId,
      Value<String?> actorNickname,
      required String actionType,
      required String summaryRu,
      Value<String?> diffJson,
      required int occurredAt,
      required String logicalChangeId,
      Value<int> rowid,
    });
typedef $$ActivityLogsTableUpdateCompanionBuilder =
    ActivityLogsCompanion Function({
      Value<String> id,
      Value<String?> scopeProjectId,
      Value<String?> scopeAreaId,
      Value<String> taskId,
      Value<String> taskTitle,
      Value<String?> actorMemberId,
      Value<String?> actorNickname,
      Value<String> actionType,
      Value<String> summaryRu,
      Value<String?> diffJson,
      Value<int> occurredAt,
      Value<String> logicalChangeId,
      Value<int> rowid,
    });

class $$ActivityLogsTableFilterComposer
    extends Composer<_$AppDatabase, $ActivityLogsTable> {
  $$ActivityLogsTableFilterComposer({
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

  ColumnFilters<String> get scopeProjectId => $composableBuilder(
    column: $table.scopeProjectId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get scopeAreaId => $composableBuilder(
    column: $table.scopeAreaId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get taskTitle => $composableBuilder(
    column: $table.taskTitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get actorMemberId => $composableBuilder(
    column: $table.actorMemberId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get actorNickname => $composableBuilder(
    column: $table.actorNickname,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get actionType => $composableBuilder(
    column: $table.actionType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get summaryRu => $composableBuilder(
    column: $table.summaryRu,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get diffJson => $composableBuilder(
    column: $table.diffJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get logicalChangeId => $composableBuilder(
    column: $table.logicalChangeId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ActivityLogsTableOrderingComposer
    extends Composer<_$AppDatabase, $ActivityLogsTable> {
  $$ActivityLogsTableOrderingComposer({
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

  ColumnOrderings<String> get scopeProjectId => $composableBuilder(
    column: $table.scopeProjectId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get scopeAreaId => $composableBuilder(
    column: $table.scopeAreaId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get taskTitle => $composableBuilder(
    column: $table.taskTitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get actorMemberId => $composableBuilder(
    column: $table.actorMemberId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get actorNickname => $composableBuilder(
    column: $table.actorNickname,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get actionType => $composableBuilder(
    column: $table.actionType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get summaryRu => $composableBuilder(
    column: $table.summaryRu,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get diffJson => $composableBuilder(
    column: $table.diffJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get logicalChangeId => $composableBuilder(
    column: $table.logicalChangeId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ActivityLogsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ActivityLogsTable> {
  $$ActivityLogsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get scopeProjectId => $composableBuilder(
    column: $table.scopeProjectId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get scopeAreaId => $composableBuilder(
    column: $table.scopeAreaId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get taskId =>
      $composableBuilder(column: $table.taskId, builder: (column) => column);

  GeneratedColumn<String> get taskTitle =>
      $composableBuilder(column: $table.taskTitle, builder: (column) => column);

  GeneratedColumn<String> get actorMemberId => $composableBuilder(
    column: $table.actorMemberId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get actorNickname => $composableBuilder(
    column: $table.actorNickname,
    builder: (column) => column,
  );

  GeneratedColumn<String> get actionType => $composableBuilder(
    column: $table.actionType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get summaryRu =>
      $composableBuilder(column: $table.summaryRu, builder: (column) => column);

  GeneratedColumn<String> get diffJson =>
      $composableBuilder(column: $table.diffJson, builder: (column) => column);

  GeneratedColumn<int> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get logicalChangeId => $composableBuilder(
    column: $table.logicalChangeId,
    builder: (column) => column,
  );
}

class $$ActivityLogsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ActivityLogsTable,
          ActivityLog,
          $$ActivityLogsTableFilterComposer,
          $$ActivityLogsTableOrderingComposer,
          $$ActivityLogsTableAnnotationComposer,
          $$ActivityLogsTableCreateCompanionBuilder,
          $$ActivityLogsTableUpdateCompanionBuilder,
          (
            ActivityLog,
            BaseReferences<_$AppDatabase, $ActivityLogsTable, ActivityLog>,
          ),
          ActivityLog,
          PrefetchHooks Function()
        > {
  $$ActivityLogsTableTableManager(_$AppDatabase db, $ActivityLogsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ActivityLogsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ActivityLogsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ActivityLogsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> scopeProjectId = const Value.absent(),
                Value<String?> scopeAreaId = const Value.absent(),
                Value<String> taskId = const Value.absent(),
                Value<String> taskTitle = const Value.absent(),
                Value<String?> actorMemberId = const Value.absent(),
                Value<String?> actorNickname = const Value.absent(),
                Value<String> actionType = const Value.absent(),
                Value<String> summaryRu = const Value.absent(),
                Value<String?> diffJson = const Value.absent(),
                Value<int> occurredAt = const Value.absent(),
                Value<String> logicalChangeId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ActivityLogsCompanion(
                id: id,
                scopeProjectId: scopeProjectId,
                scopeAreaId: scopeAreaId,
                taskId: taskId,
                taskTitle: taskTitle,
                actorMemberId: actorMemberId,
                actorNickname: actorNickname,
                actionType: actionType,
                summaryRu: summaryRu,
                diffJson: diffJson,
                occurredAt: occurredAt,
                logicalChangeId: logicalChangeId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> scopeProjectId = const Value.absent(),
                Value<String?> scopeAreaId = const Value.absent(),
                required String taskId,
                required String taskTitle,
                Value<String?> actorMemberId = const Value.absent(),
                Value<String?> actorNickname = const Value.absent(),
                required String actionType,
                required String summaryRu,
                Value<String?> diffJson = const Value.absent(),
                required int occurredAt,
                required String logicalChangeId,
                Value<int> rowid = const Value.absent(),
              }) => ActivityLogsCompanion.insert(
                id: id,
                scopeProjectId: scopeProjectId,
                scopeAreaId: scopeAreaId,
                taskId: taskId,
                taskTitle: taskTitle,
                actorMemberId: actorMemberId,
                actorNickname: actorNickname,
                actionType: actionType,
                summaryRu: summaryRu,
                diffJson: diffJson,
                occurredAt: occurredAt,
                logicalChangeId: logicalChangeId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ActivityLogsTable, ActivityLog>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $ActivityLogsTable,
                    ActivityLog
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ActivityLogsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ActivityLogsTable,
      ActivityLog,
      $$ActivityLogsTableFilterComposer,
      $$ActivityLogsTableOrderingComposer,
      $$ActivityLogsTableAnnotationComposer,
      $$ActivityLogsTableCreateCompanionBuilder,
      $$ActivityLogsTableUpdateCompanionBuilder,
      (
        ActivityLog,
        BaseReferences<_$AppDatabase, $ActivityLogsTable, ActivityLog>,
      ),
      ActivityLog,
      PrefetchHooks Function()
    >;
typedef $$LocalPrefsTableCreateCompanionBuilder = LocalPrefsCompanion Function({
  required String key,
  required String valueJson,
  required int updatedAt,
  Value<int> rowid,
});
typedef $$LocalPrefsTableUpdateCompanionBuilder = LocalPrefsCompanion Function({
  Value<String> key,
  Value<String> valueJson,
  Value<int> updatedAt,
  Value<int> rowid,
});

class $$LocalPrefsTableFilterComposer
    extends Composer<_$AppDatabase, $LocalPrefsTable> {
  $$LocalPrefsTableFilterComposer({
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

  ColumnFilters<String> get valueJson => $composableBuilder(
    column: $table.valueJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalPrefsTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalPrefsTable> {
  $$LocalPrefsTableOrderingComposer({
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

  ColumnOrderings<String> get valueJson => $composableBuilder(
    column: $table.valueJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalPrefsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalPrefsTable> {
  $$LocalPrefsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get valueJson =>
      $composableBuilder(column: $table.valueJson, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$LocalPrefsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalPrefsTable,
          LocalPref,
          $$LocalPrefsTableFilterComposer,
          $$LocalPrefsTableOrderingComposer,
          $$LocalPrefsTableAnnotationComposer,
          $$LocalPrefsTableCreateCompanionBuilder,
          $$LocalPrefsTableUpdateCompanionBuilder,
          (
            LocalPref,
            BaseReferences<_$AppDatabase, $LocalPrefsTable, LocalPref>,
          ),
          LocalPref,
          PrefetchHooks Function()
        > {
  $$LocalPrefsTableTableManager(_$AppDatabase db, $LocalPrefsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalPrefsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalPrefsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalPrefsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> valueJson = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalPrefsCompanion(
                key: key,
                valueJson: valueJson,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String key,
                required String valueJson,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => LocalPrefsCompanion.insert(
                key: key,
                valueJson: valueJson,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalPrefsTable, LocalPref>(table),
                  BaseReferences<_$AppDatabase, $LocalPrefsTable, LocalPref>(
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

typedef $$LocalPrefsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalPrefsTable,
      LocalPref,
      $$LocalPrefsTableFilterComposer,
      $$LocalPrefsTableOrderingComposer,
      $$LocalPrefsTableAnnotationComposer,
      $$LocalPrefsTableCreateCompanionBuilder,
      $$LocalPrefsTableUpdateCompanionBuilder,
      (LocalPref, BaseReferences<_$AppDatabase, $LocalPrefsTable, LocalPref>),
      LocalPref,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$AreasTableTableManager get areas =>
      $$AreasTableTableManager(_db, _db.areas);
  $$TagsTableTableManager get tags => $$TagsTableTableManager(_db, _db.tags);
  $$EntityLinksTableTableManager get entityLinks =>
      $$EntityLinksTableTableManager(_db, _db.entityLinks);
  $$AppSettingsTableTableManager get appSettings =>
      $$AppSettingsTableTableManager(_db, _db.appSettings);
  $$ProjectsTableTableManager get projects =>
      $$ProjectsTableTableManager(_db, _db.projects);
  $$SectionsTableTableManager get sections =>
      $$SectionsTableTableManager(_db, _db.sections);
  $$TasksTableTableManager get tasks =>
      $$TasksTableTableManager(_db, _db.tasks);
  $$SubtasksTableTableManager get subtasks =>
      $$SubtasksTableTableManager(_db, _db.subtasks);
  $$TaskTagsTableTableManager get taskTags =>
      $$TaskTagsTableTableManager(_db, _db.taskTags);
  $$SavedFiltersTableTableManager get savedFilters =>
      $$SavedFiltersTableTableManager(_db, _db.savedFilters);
  $$HabitsTableTableManager get habits =>
      $$HabitsTableTableManager(_db, _db.habits);
  $$HabitLogsTableTableManager get habitLogs =>
      $$HabitLogsTableTableManager(_db, _db.habitLogs);
  $$GoalsTableTableManager get goals =>
      $$GoalsTableTableManager(_db, _db.goals);
  $$ReviewsTableTableManager get reviews =>
      $$ReviewsTableTableManager(_db, _db.reviews);
  $$HealthDailyLogsTableTableManager get healthDailyLogs =>
      $$HealthDailyLogsTableTableManager(_db, _db.healthDailyLogs);
  $$SyncCursorsTableTableManager get syncCursors =>
      $$SyncCursorsTableTableManager(_db, _db.syncCursors);
  $$AppliedEventsTableTableManager get appliedEvents =>
      $$AppliedEventsTableTableManager(_db, _db.appliedEvents);
  $$FieldClocksTableTableManager get fieldClocks =>
      $$FieldClocksTableTableManager(_db, _db.fieldClocks);
  $$ProjectMembersTableTableManager get projectMembers =>
      $$ProjectMembersTableTableManager(_db, _db.projectMembers);
  $$ProjectWebDavConfigsTableTableManager get projectWebDavConfigs =>
      $$ProjectWebDavConfigsTableTableManager(_db, _db.projectWebDavConfigs);
  $$ActivityLogsTableTableManager get activityLogs =>
      $$ActivityLogsTableTableManager(_db, _db.activityLogs);
  $$LocalPrefsTableTableManager get localPrefs =>
      $$LocalPrefsTableTableManager(_db, _db.localPrefs);
}
