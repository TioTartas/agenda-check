// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'base_de_datos.dart';

// ignore_for_file: type=lint
class $PromocionesTable extends Promociones
    with TableInfo<$PromocionesTable, Promocion> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PromocionesTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _nombreMeta = const VerificationMeta('nombre');
  @override
  late final GeneratedColumn<String> nombre = GeneratedColumn<String>(
    'nombre',
    aliasedName,
    false,
    check: () => ComparableExpr(nombre.length).isBiggerThanValue(0),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _visitasNecesariasMeta = const VerificationMeta(
    'visitasNecesarias',
  );
  @override
  late final GeneratedColumn<int> visitasNecesarias = GeneratedColumn<int>(
    'visitas_necesarias',
    aliasedName,
    false,
    check: () => ComparableExpr(visitasNecesarias).isBiggerOrEqualValue(1),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<TipoPremio, String> tipoPremio =
      GeneratedColumn<String>(
        'tipo_premio',
        aliasedName,
        false,
        check: () => tipoPremio.isIn(TipoPremio.values.map((e) => e.name)),
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<TipoPremio>($PromocionesTable.$convertertipoPremio);
  static const VerificationMeta _descuentoPorcentajeMeta =
      const VerificationMeta('descuentoPorcentaje');
  @override
  late final GeneratedColumn<int> descuentoPorcentaje = GeneratedColumn<int>(
    'descuento_porcentaje',
    aliasedName,
    true,
    check: () =>
        ComparableExpr(descuentoPorcentaje).isBetweenValues(1, 100) |
        descuentoPorcentaje.isNull(),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _activaMeta = const VerificationMeta('activa');
  @override
  late final GeneratedColumn<bool> activa = GeneratedColumn<bool>(
    'activa',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("activa" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _creadaEnMeta = const VerificationMeta(
    'creadaEn',
  );
  @override
  late final GeneratedColumn<DateTime> creadaEn = GeneratedColumn<DateTime>(
    'creada_en',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    nombre,
    visitasNecesarias,
    tipoPremio,
    descuentoPorcentaje,
    activa,
    creadaEn,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'promociones';
  @override
  VerificationContext validateIntegrity(
    Insertable<Promocion> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('nombre')) {
      context.handle(
        _nombreMeta,
        nombre.isAcceptableOrUnknown(data['nombre']!, _nombreMeta),
      );
    } else if (isInserting) {
      context.missing(_nombreMeta);
    }
    if (data.containsKey('visitas_necesarias')) {
      context.handle(
        _visitasNecesariasMeta,
        visitasNecesarias.isAcceptableOrUnknown(
          data['visitas_necesarias']!,
          _visitasNecesariasMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_visitasNecesariasMeta);
    }
    if (data.containsKey('descuento_porcentaje')) {
      context.handle(
        _descuentoPorcentajeMeta,
        descuentoPorcentaje.isAcceptableOrUnknown(
          data['descuento_porcentaje']!,
          _descuentoPorcentajeMeta,
        ),
      );
    }
    if (data.containsKey('activa')) {
      context.handle(
        _activaMeta,
        activa.isAcceptableOrUnknown(data['activa']!, _activaMeta),
      );
    }
    if (data.containsKey('creada_en')) {
      context.handle(
        _creadaEnMeta,
        creadaEn.isAcceptableOrUnknown(data['creada_en']!, _creadaEnMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Promocion map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Promocion(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      nombre: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nombre'],
      )!,
      visitasNecesarias: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}visitas_necesarias'],
      )!,
      tipoPremio: $PromocionesTable.$convertertipoPremio.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}tipo_premio'],
        )!,
      ),
      descuentoPorcentaje: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}descuento_porcentaje'],
      ),
      activa: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}activa'],
      )!,
      creadaEn: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}creada_en'],
      )!,
    );
  }

  @override
  $PromocionesTable createAlias(String alias) {
    return $PromocionesTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<TipoPremio, String, String> $convertertipoPremio =
      const EnumNameConverter<TipoPremio>(TipoPremio.values);
}

class Promocion extends DataClass implements Insertable<Promocion> {
  final int id;
  final String nombre;
  final int visitasNecesarias;
  final TipoPremio tipoPremio;
  final int? descuentoPorcentaje;
  final bool activa;
  final DateTime creadaEn;
  const Promocion({
    required this.id,
    required this.nombre,
    required this.visitasNecesarias,
    required this.tipoPremio,
    this.descuentoPorcentaje,
    required this.activa,
    required this.creadaEn,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['nombre'] = Variable<String>(nombre);
    map['visitas_necesarias'] = Variable<int>(visitasNecesarias);
    {
      map['tipo_premio'] = Variable<String>(
        $PromocionesTable.$convertertipoPremio.toSql(tipoPremio),
      );
    }
    if (!nullToAbsent || descuentoPorcentaje != null) {
      map['descuento_porcentaje'] = Variable<int>(descuentoPorcentaje);
    }
    map['activa'] = Variable<bool>(activa);
    map['creada_en'] = Variable<DateTime>(creadaEn);
    return map;
  }

  PromocionesCompanion toCompanion(bool nullToAbsent) {
    return PromocionesCompanion(
      id: Value(id),
      nombre: Value(nombre),
      visitasNecesarias: Value(visitasNecesarias),
      tipoPremio: Value(tipoPremio),
      descuentoPorcentaje: descuentoPorcentaje == null && nullToAbsent
          ? const Value.absent()
          : Value(descuentoPorcentaje),
      activa: Value(activa),
      creadaEn: Value(creadaEn),
    );
  }

  factory Promocion.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Promocion(
      id: serializer.fromJson<int>(json['id']),
      nombre: serializer.fromJson<String>(json['nombre']),
      visitasNecesarias: serializer.fromJson<int>(json['visitasNecesarias']),
      tipoPremio: $PromocionesTable.$convertertipoPremio.fromJson(
        serializer.fromJson<String>(json['tipoPremio']),
      ),
      descuentoPorcentaje: serializer.fromJson<int?>(
        json['descuentoPorcentaje'],
      ),
      activa: serializer.fromJson<bool>(json['activa']),
      creadaEn: serializer.fromJson<DateTime>(json['creadaEn']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'nombre': serializer.toJson<String>(nombre),
      'visitasNecesarias': serializer.toJson<int>(visitasNecesarias),
      'tipoPremio': serializer.toJson<String>(
        $PromocionesTable.$convertertipoPremio.toJson(tipoPremio),
      ),
      'descuentoPorcentaje': serializer.toJson<int?>(descuentoPorcentaje),
      'activa': serializer.toJson<bool>(activa),
      'creadaEn': serializer.toJson<DateTime>(creadaEn),
    };
  }

  Promocion copyWith({
    int? id,
    String? nombre,
    int? visitasNecesarias,
    TipoPremio? tipoPremio,
    Value<int?> descuentoPorcentaje = const Value.absent(),
    bool? activa,
    DateTime? creadaEn,
  }) => Promocion(
    id: id ?? this.id,
    nombre: nombre ?? this.nombre,
    visitasNecesarias: visitasNecesarias ?? this.visitasNecesarias,
    tipoPremio: tipoPremio ?? this.tipoPremio,
    descuentoPorcentaje: descuentoPorcentaje.present
        ? descuentoPorcentaje.value
        : this.descuentoPorcentaje,
    activa: activa ?? this.activa,
    creadaEn: creadaEn ?? this.creadaEn,
  );
  Promocion copyWithCompanion(PromocionesCompanion data) {
    return Promocion(
      id: data.id.present ? data.id.value : this.id,
      nombre: data.nombre.present ? data.nombre.value : this.nombre,
      visitasNecesarias: data.visitasNecesarias.present
          ? data.visitasNecesarias.value
          : this.visitasNecesarias,
      tipoPremio: data.tipoPremio.present
          ? data.tipoPremio.value
          : this.tipoPremio,
      descuentoPorcentaje: data.descuentoPorcentaje.present
          ? data.descuentoPorcentaje.value
          : this.descuentoPorcentaje,
      activa: data.activa.present ? data.activa.value : this.activa,
      creadaEn: data.creadaEn.present ? data.creadaEn.value : this.creadaEn,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Promocion(')
          ..write('id: $id, ')
          ..write('nombre: $nombre, ')
          ..write('visitasNecesarias: $visitasNecesarias, ')
          ..write('tipoPremio: $tipoPremio, ')
          ..write('descuentoPorcentaje: $descuentoPorcentaje, ')
          ..write('activa: $activa, ')
          ..write('creadaEn: $creadaEn')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    nombre,
    visitasNecesarias,
    tipoPremio,
    descuentoPorcentaje,
    activa,
    creadaEn,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Promocion &&
          other.id == this.id &&
          other.nombre == this.nombre &&
          other.visitasNecesarias == this.visitasNecesarias &&
          other.tipoPremio == this.tipoPremio &&
          other.descuentoPorcentaje == this.descuentoPorcentaje &&
          other.activa == this.activa &&
          other.creadaEn == this.creadaEn);
}

class PromocionesCompanion extends UpdateCompanion<Promocion> {
  final Value<int> id;
  final Value<String> nombre;
  final Value<int> visitasNecesarias;
  final Value<TipoPremio> tipoPremio;
  final Value<int?> descuentoPorcentaje;
  final Value<bool> activa;
  final Value<DateTime> creadaEn;
  const PromocionesCompanion({
    this.id = const Value.absent(),
    this.nombre = const Value.absent(),
    this.visitasNecesarias = const Value.absent(),
    this.tipoPremio = const Value.absent(),
    this.descuentoPorcentaje = const Value.absent(),
    this.activa = const Value.absent(),
    this.creadaEn = const Value.absent(),
  });
  PromocionesCompanion.insert({
    this.id = const Value.absent(),
    required String nombre,
    required int visitasNecesarias,
    required TipoPremio tipoPremio,
    this.descuentoPorcentaje = const Value.absent(),
    this.activa = const Value.absent(),
    this.creadaEn = const Value.absent(),
  }) : nombre = Value(nombre),
       visitasNecesarias = Value(visitasNecesarias),
       tipoPremio = Value(tipoPremio);
  static Insertable<Promocion> custom({
    Expression<int>? id,
    Expression<String>? nombre,
    Expression<int>? visitasNecesarias,
    Expression<String>? tipoPremio,
    Expression<int>? descuentoPorcentaje,
    Expression<bool>? activa,
    Expression<DateTime>? creadaEn,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (nombre != null) 'nombre': nombre,
      if (visitasNecesarias != null) 'visitas_necesarias': visitasNecesarias,
      if (tipoPremio != null) 'tipo_premio': tipoPremio,
      if (descuentoPorcentaje != null)
        'descuento_porcentaje': descuentoPorcentaje,
      if (activa != null) 'activa': activa,
      if (creadaEn != null) 'creada_en': creadaEn,
    });
  }

  PromocionesCompanion copyWith({
    Value<int>? id,
    Value<String>? nombre,
    Value<int>? visitasNecesarias,
    Value<TipoPremio>? tipoPremio,
    Value<int?>? descuentoPorcentaje,
    Value<bool>? activa,
    Value<DateTime>? creadaEn,
  }) {
    return PromocionesCompanion(
      id: id ?? this.id,
      nombre: nombre ?? this.nombre,
      visitasNecesarias: visitasNecesarias ?? this.visitasNecesarias,
      tipoPremio: tipoPremio ?? this.tipoPremio,
      descuentoPorcentaje: descuentoPorcentaje ?? this.descuentoPorcentaje,
      activa: activa ?? this.activa,
      creadaEn: creadaEn ?? this.creadaEn,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (nombre.present) {
      map['nombre'] = Variable<String>(nombre.value);
    }
    if (visitasNecesarias.present) {
      map['visitas_necesarias'] = Variable<int>(visitasNecesarias.value);
    }
    if (tipoPremio.present) {
      map['tipo_premio'] = Variable<String>(
        $PromocionesTable.$convertertipoPremio.toSql(tipoPremio.value),
      );
    }
    if (descuentoPorcentaje.present) {
      map['descuento_porcentaje'] = Variable<int>(descuentoPorcentaje.value);
    }
    if (activa.present) {
      map['activa'] = Variable<bool>(activa.value);
    }
    if (creadaEn.present) {
      map['creada_en'] = Variable<DateTime>(creadaEn.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PromocionesCompanion(')
          ..write('id: $id, ')
          ..write('nombre: $nombre, ')
          ..write('visitasNecesarias: $visitasNecesarias, ')
          ..write('tipoPremio: $tipoPremio, ')
          ..write('descuentoPorcentaje: $descuentoPorcentaje, ')
          ..write('activa: $activa, ')
          ..write('creadaEn: $creadaEn')
          ..write(')'))
        .toString();
  }
}

class $ClientesTable extends Clientes with TableInfo<$ClientesTable, Cliente> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ClientesTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _nombreMeta = const VerificationMeta('nombre');
  @override
  late final GeneratedColumn<String> nombre = GeneratedColumn<String>(
    'nombre',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _telefonoMeta = const VerificationMeta(
    'telefono',
  );
  @override
  late final GeneratedColumn<String> telefono = GeneratedColumn<String>(
    'telefono',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _cumpleanosMeta = const VerificationMeta(
    'cumpleanos',
  );
  @override
  late final GeneratedColumn<DateTime> cumpleanos = GeneratedColumn<DateTime>(
    'cumpleanos',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _notasMeta = const VerificationMeta('notas');
  @override
  late final GeneratedColumn<String> notas = GeneratedColumn<String>(
    'notas',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fidelidadDesdeMeta = const VerificationMeta(
    'fidelidadDesde',
  );
  @override
  late final GeneratedColumn<DateTime> fidelidadDesde =
      GeneratedColumn<DateTime>(
        'fidelidad_desde',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _promocionIdMeta = const VerificationMeta(
    'promocionId',
  );
  @override
  late final GeneratedColumn<int> promocionId = GeneratedColumn<int>(
    'promocion_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES promociones (id)',
    ),
  );
  static const VerificationMeta _creadaEnMeta = const VerificationMeta(
    'creadaEn',
  );
  @override
  late final GeneratedColumn<DateTime> creadaEn = GeneratedColumn<DateTime>(
    'creada_en',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    nombre,
    telefono,
    cumpleanos,
    notas,
    fidelidadDesde,
    promocionId,
    creadaEn,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'clientes';
  @override
  VerificationContext validateIntegrity(
    Insertable<Cliente> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('nombre')) {
      context.handle(
        _nombreMeta,
        nombre.isAcceptableOrUnknown(data['nombre']!, _nombreMeta),
      );
    } else if (isInserting) {
      context.missing(_nombreMeta);
    }
    if (data.containsKey('telefono')) {
      context.handle(
        _telefonoMeta,
        telefono.isAcceptableOrUnknown(data['telefono']!, _telefonoMeta),
      );
    }
    if (data.containsKey('cumpleanos')) {
      context.handle(
        _cumpleanosMeta,
        cumpleanos.isAcceptableOrUnknown(data['cumpleanos']!, _cumpleanosMeta),
      );
    }
    if (data.containsKey('notas')) {
      context.handle(
        _notasMeta,
        notas.isAcceptableOrUnknown(data['notas']!, _notasMeta),
      );
    }
    if (data.containsKey('fidelidad_desde')) {
      context.handle(
        _fidelidadDesdeMeta,
        fidelidadDesde.isAcceptableOrUnknown(
          data['fidelidad_desde']!,
          _fidelidadDesdeMeta,
        ),
      );
    }
    if (data.containsKey('promocion_id')) {
      context.handle(
        _promocionIdMeta,
        promocionId.isAcceptableOrUnknown(
          data['promocion_id']!,
          _promocionIdMeta,
        ),
      );
    }
    if (data.containsKey('creada_en')) {
      context.handle(
        _creadaEnMeta,
        creadaEn.isAcceptableOrUnknown(data['creada_en']!, _creadaEnMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Cliente map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Cliente(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      nombre: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nombre'],
      )!,
      telefono: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}telefono'],
      ),
      cumpleanos: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}cumpleanos'],
      ),
      notas: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notas'],
      ),
      fidelidadDesde: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}fidelidad_desde'],
      ),
      promocionId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}promocion_id'],
      ),
      creadaEn: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}creada_en'],
      )!,
    );
  }

  @override
  $ClientesTable createAlias(String alias) {
    return $ClientesTable(attachedDatabase, alias);
  }
}

class Cliente extends DataClass implements Insertable<Cliente> {
  final int id;
  final String nombre;
  final String? telefono;
  final DateTime? cumpleanos;
  final String? notas;
  final DateTime? fidelidadDesde;
  final int? promocionId;
  final DateTime creadaEn;
  const Cliente({
    required this.id,
    required this.nombre,
    this.telefono,
    this.cumpleanos,
    this.notas,
    this.fidelidadDesde,
    this.promocionId,
    required this.creadaEn,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['nombre'] = Variable<String>(nombre);
    if (!nullToAbsent || telefono != null) {
      map['telefono'] = Variable<String>(telefono);
    }
    if (!nullToAbsent || cumpleanos != null) {
      map['cumpleanos'] = Variable<DateTime>(cumpleanos);
    }
    if (!nullToAbsent || notas != null) {
      map['notas'] = Variable<String>(notas);
    }
    if (!nullToAbsent || fidelidadDesde != null) {
      map['fidelidad_desde'] = Variable<DateTime>(fidelidadDesde);
    }
    if (!nullToAbsent || promocionId != null) {
      map['promocion_id'] = Variable<int>(promocionId);
    }
    map['creada_en'] = Variable<DateTime>(creadaEn);
    return map;
  }

  ClientesCompanion toCompanion(bool nullToAbsent) {
    return ClientesCompanion(
      id: Value(id),
      nombre: Value(nombre),
      telefono: telefono == null && nullToAbsent
          ? const Value.absent()
          : Value(telefono),
      cumpleanos: cumpleanos == null && nullToAbsent
          ? const Value.absent()
          : Value(cumpleanos),
      notas: notas == null && nullToAbsent
          ? const Value.absent()
          : Value(notas),
      fidelidadDesde: fidelidadDesde == null && nullToAbsent
          ? const Value.absent()
          : Value(fidelidadDesde),
      promocionId: promocionId == null && nullToAbsent
          ? const Value.absent()
          : Value(promocionId),
      creadaEn: Value(creadaEn),
    );
  }

  factory Cliente.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Cliente(
      id: serializer.fromJson<int>(json['id']),
      nombre: serializer.fromJson<String>(json['nombre']),
      telefono: serializer.fromJson<String?>(json['telefono']),
      cumpleanos: serializer.fromJson<DateTime?>(json['cumpleanos']),
      notas: serializer.fromJson<String?>(json['notas']),
      fidelidadDesde: serializer.fromJson<DateTime?>(json['fidelidadDesde']),
      promocionId: serializer.fromJson<int?>(json['promocionId']),
      creadaEn: serializer.fromJson<DateTime>(json['creadaEn']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'nombre': serializer.toJson<String>(nombre),
      'telefono': serializer.toJson<String?>(telefono),
      'cumpleanos': serializer.toJson<DateTime?>(cumpleanos),
      'notas': serializer.toJson<String?>(notas),
      'fidelidadDesde': serializer.toJson<DateTime?>(fidelidadDesde),
      'promocionId': serializer.toJson<int?>(promocionId),
      'creadaEn': serializer.toJson<DateTime>(creadaEn),
    };
  }

  Cliente copyWith({
    int? id,
    String? nombre,
    Value<String?> telefono = const Value.absent(),
    Value<DateTime?> cumpleanos = const Value.absent(),
    Value<String?> notas = const Value.absent(),
    Value<DateTime?> fidelidadDesde = const Value.absent(),
    Value<int?> promocionId = const Value.absent(),
    DateTime? creadaEn,
  }) => Cliente(
    id: id ?? this.id,
    nombre: nombre ?? this.nombre,
    telefono: telefono.present ? telefono.value : this.telefono,
    cumpleanos: cumpleanos.present ? cumpleanos.value : this.cumpleanos,
    notas: notas.present ? notas.value : this.notas,
    fidelidadDesde: fidelidadDesde.present
        ? fidelidadDesde.value
        : this.fidelidadDesde,
    promocionId: promocionId.present ? promocionId.value : this.promocionId,
    creadaEn: creadaEn ?? this.creadaEn,
  );
  Cliente copyWithCompanion(ClientesCompanion data) {
    return Cliente(
      id: data.id.present ? data.id.value : this.id,
      nombre: data.nombre.present ? data.nombre.value : this.nombre,
      telefono: data.telefono.present ? data.telefono.value : this.telefono,
      cumpleanos: data.cumpleanos.present
          ? data.cumpleanos.value
          : this.cumpleanos,
      notas: data.notas.present ? data.notas.value : this.notas,
      fidelidadDesde: data.fidelidadDesde.present
          ? data.fidelidadDesde.value
          : this.fidelidadDesde,
      promocionId: data.promocionId.present
          ? data.promocionId.value
          : this.promocionId,
      creadaEn: data.creadaEn.present ? data.creadaEn.value : this.creadaEn,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Cliente(')
          ..write('id: $id, ')
          ..write('nombre: $nombre, ')
          ..write('telefono: $telefono, ')
          ..write('cumpleanos: $cumpleanos, ')
          ..write('notas: $notas, ')
          ..write('fidelidadDesde: $fidelidadDesde, ')
          ..write('promocionId: $promocionId, ')
          ..write('creadaEn: $creadaEn')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    nombre,
    telefono,
    cumpleanos,
    notas,
    fidelidadDesde,
    promocionId,
    creadaEn,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Cliente &&
          other.id == this.id &&
          other.nombre == this.nombre &&
          other.telefono == this.telefono &&
          other.cumpleanos == this.cumpleanos &&
          other.notas == this.notas &&
          other.fidelidadDesde == this.fidelidadDesde &&
          other.promocionId == this.promocionId &&
          other.creadaEn == this.creadaEn);
}

class ClientesCompanion extends UpdateCompanion<Cliente> {
  final Value<int> id;
  final Value<String> nombre;
  final Value<String?> telefono;
  final Value<DateTime?> cumpleanos;
  final Value<String?> notas;
  final Value<DateTime?> fidelidadDesde;
  final Value<int?> promocionId;
  final Value<DateTime> creadaEn;
  const ClientesCompanion({
    this.id = const Value.absent(),
    this.nombre = const Value.absent(),
    this.telefono = const Value.absent(),
    this.cumpleanos = const Value.absent(),
    this.notas = const Value.absent(),
    this.fidelidadDesde = const Value.absent(),
    this.promocionId = const Value.absent(),
    this.creadaEn = const Value.absent(),
  });
  ClientesCompanion.insert({
    this.id = const Value.absent(),
    required String nombre,
    this.telefono = const Value.absent(),
    this.cumpleanos = const Value.absent(),
    this.notas = const Value.absent(),
    this.fidelidadDesde = const Value.absent(),
    this.promocionId = const Value.absent(),
    this.creadaEn = const Value.absent(),
  }) : nombre = Value(nombre);
  static Insertable<Cliente> custom({
    Expression<int>? id,
    Expression<String>? nombre,
    Expression<String>? telefono,
    Expression<DateTime>? cumpleanos,
    Expression<String>? notas,
    Expression<DateTime>? fidelidadDesde,
    Expression<int>? promocionId,
    Expression<DateTime>? creadaEn,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (nombre != null) 'nombre': nombre,
      if (telefono != null) 'telefono': telefono,
      if (cumpleanos != null) 'cumpleanos': cumpleanos,
      if (notas != null) 'notas': notas,
      if (fidelidadDesde != null) 'fidelidad_desde': fidelidadDesde,
      if (promocionId != null) 'promocion_id': promocionId,
      if (creadaEn != null) 'creada_en': creadaEn,
    });
  }

  ClientesCompanion copyWith({
    Value<int>? id,
    Value<String>? nombre,
    Value<String?>? telefono,
    Value<DateTime?>? cumpleanos,
    Value<String?>? notas,
    Value<DateTime?>? fidelidadDesde,
    Value<int?>? promocionId,
    Value<DateTime>? creadaEn,
  }) {
    return ClientesCompanion(
      id: id ?? this.id,
      nombre: nombre ?? this.nombre,
      telefono: telefono ?? this.telefono,
      cumpleanos: cumpleanos ?? this.cumpleanos,
      notas: notas ?? this.notas,
      fidelidadDesde: fidelidadDesde ?? this.fidelidadDesde,
      promocionId: promocionId ?? this.promocionId,
      creadaEn: creadaEn ?? this.creadaEn,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (nombre.present) {
      map['nombre'] = Variable<String>(nombre.value);
    }
    if (telefono.present) {
      map['telefono'] = Variable<String>(telefono.value);
    }
    if (cumpleanos.present) {
      map['cumpleanos'] = Variable<DateTime>(cumpleanos.value);
    }
    if (notas.present) {
      map['notas'] = Variable<String>(notas.value);
    }
    if (fidelidadDesde.present) {
      map['fidelidad_desde'] = Variable<DateTime>(fidelidadDesde.value);
    }
    if (promocionId.present) {
      map['promocion_id'] = Variable<int>(promocionId.value);
    }
    if (creadaEn.present) {
      map['creada_en'] = Variable<DateTime>(creadaEn.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ClientesCompanion(')
          ..write('id: $id, ')
          ..write('nombre: $nombre, ')
          ..write('telefono: $telefono, ')
          ..write('cumpleanos: $cumpleanos, ')
          ..write('notas: $notas, ')
          ..write('fidelidadDesde: $fidelidadDesde, ')
          ..write('promocionId: $promocionId, ')
          ..write('creadaEn: $creadaEn')
          ..write(')'))
        .toString();
  }
}

class $ServiciosTable extends Servicios
    with TableInfo<$ServiciosTable, Servicio> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ServiciosTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _nombreMeta = const VerificationMeta('nombre');
  @override
  late final GeneratedColumn<String> nombre = GeneratedColumn<String>(
    'nombre',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _duracionMinutosMeta = const VerificationMeta(
    'duracionMinutos',
  );
  @override
  late final GeneratedColumn<int> duracionMinutos = GeneratedColumn<int>(
    'duracion_minutos',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _precioMeta = const VerificationMeta('precio');
  @override
  late final GeneratedColumn<double> precio = GeneratedColumn<double>(
    'precio',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _activoMeta = const VerificationMeta('activo');
  @override
  late final GeneratedColumn<bool> activo = GeneratedColumn<bool>(
    'activo',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("activo" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    nombre,
    duracionMinutos,
    precio,
    activo,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'servicios';
  @override
  VerificationContext validateIntegrity(
    Insertable<Servicio> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('nombre')) {
      context.handle(
        _nombreMeta,
        nombre.isAcceptableOrUnknown(data['nombre']!, _nombreMeta),
      );
    } else if (isInserting) {
      context.missing(_nombreMeta);
    }
    if (data.containsKey('duracion_minutos')) {
      context.handle(
        _duracionMinutosMeta,
        duracionMinutos.isAcceptableOrUnknown(
          data['duracion_minutos']!,
          _duracionMinutosMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_duracionMinutosMeta);
    }
    if (data.containsKey('precio')) {
      context.handle(
        _precioMeta,
        precio.isAcceptableOrUnknown(data['precio']!, _precioMeta),
      );
    }
    if (data.containsKey('activo')) {
      context.handle(
        _activoMeta,
        activo.isAcceptableOrUnknown(data['activo']!, _activoMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Servicio map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Servicio(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      nombre: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nombre'],
      )!,
      duracionMinutos: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duracion_minutos'],
      )!,
      precio: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}precio'],
      ),
      activo: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}activo'],
      )!,
    );
  }

  @override
  $ServiciosTable createAlias(String alias) {
    return $ServiciosTable(attachedDatabase, alias);
  }
}

class Servicio extends DataClass implements Insertable<Servicio> {
  final int id;
  final String nombre;
  final int duracionMinutos;
  final double? precio;
  final bool activo;
  const Servicio({
    required this.id,
    required this.nombre,
    required this.duracionMinutos,
    this.precio,
    required this.activo,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['nombre'] = Variable<String>(nombre);
    map['duracion_minutos'] = Variable<int>(duracionMinutos);
    if (!nullToAbsent || precio != null) {
      map['precio'] = Variable<double>(precio);
    }
    map['activo'] = Variable<bool>(activo);
    return map;
  }

  ServiciosCompanion toCompanion(bool nullToAbsent) {
    return ServiciosCompanion(
      id: Value(id),
      nombre: Value(nombre),
      duracionMinutos: Value(duracionMinutos),
      precio: precio == null && nullToAbsent
          ? const Value.absent()
          : Value(precio),
      activo: Value(activo),
    );
  }

  factory Servicio.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Servicio(
      id: serializer.fromJson<int>(json['id']),
      nombre: serializer.fromJson<String>(json['nombre']),
      duracionMinutos: serializer.fromJson<int>(json['duracionMinutos']),
      precio: serializer.fromJson<double?>(json['precio']),
      activo: serializer.fromJson<bool>(json['activo']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'nombre': serializer.toJson<String>(nombre),
      'duracionMinutos': serializer.toJson<int>(duracionMinutos),
      'precio': serializer.toJson<double?>(precio),
      'activo': serializer.toJson<bool>(activo),
    };
  }

  Servicio copyWith({
    int? id,
    String? nombre,
    int? duracionMinutos,
    Value<double?> precio = const Value.absent(),
    bool? activo,
  }) => Servicio(
    id: id ?? this.id,
    nombre: nombre ?? this.nombre,
    duracionMinutos: duracionMinutos ?? this.duracionMinutos,
    precio: precio.present ? precio.value : this.precio,
    activo: activo ?? this.activo,
  );
  Servicio copyWithCompanion(ServiciosCompanion data) {
    return Servicio(
      id: data.id.present ? data.id.value : this.id,
      nombre: data.nombre.present ? data.nombre.value : this.nombre,
      duracionMinutos: data.duracionMinutos.present
          ? data.duracionMinutos.value
          : this.duracionMinutos,
      precio: data.precio.present ? data.precio.value : this.precio,
      activo: data.activo.present ? data.activo.value : this.activo,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Servicio(')
          ..write('id: $id, ')
          ..write('nombre: $nombre, ')
          ..write('duracionMinutos: $duracionMinutos, ')
          ..write('precio: $precio, ')
          ..write('activo: $activo')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, nombre, duracionMinutos, precio, activo);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Servicio &&
          other.id == this.id &&
          other.nombre == this.nombre &&
          other.duracionMinutos == this.duracionMinutos &&
          other.precio == this.precio &&
          other.activo == this.activo);
}

class ServiciosCompanion extends UpdateCompanion<Servicio> {
  final Value<int> id;
  final Value<String> nombre;
  final Value<int> duracionMinutos;
  final Value<double?> precio;
  final Value<bool> activo;
  const ServiciosCompanion({
    this.id = const Value.absent(),
    this.nombre = const Value.absent(),
    this.duracionMinutos = const Value.absent(),
    this.precio = const Value.absent(),
    this.activo = const Value.absent(),
  });
  ServiciosCompanion.insert({
    this.id = const Value.absent(),
    required String nombre,
    required int duracionMinutos,
    this.precio = const Value.absent(),
    this.activo = const Value.absent(),
  }) : nombre = Value(nombre),
       duracionMinutos = Value(duracionMinutos);
  static Insertable<Servicio> custom({
    Expression<int>? id,
    Expression<String>? nombre,
    Expression<int>? duracionMinutos,
    Expression<double>? precio,
    Expression<bool>? activo,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (nombre != null) 'nombre': nombre,
      if (duracionMinutos != null) 'duracion_minutos': duracionMinutos,
      if (precio != null) 'precio': precio,
      if (activo != null) 'activo': activo,
    });
  }

  ServiciosCompanion copyWith({
    Value<int>? id,
    Value<String>? nombre,
    Value<int>? duracionMinutos,
    Value<double?>? precio,
    Value<bool>? activo,
  }) {
    return ServiciosCompanion(
      id: id ?? this.id,
      nombre: nombre ?? this.nombre,
      duracionMinutos: duracionMinutos ?? this.duracionMinutos,
      precio: precio ?? this.precio,
      activo: activo ?? this.activo,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (nombre.present) {
      map['nombre'] = Variable<String>(nombre.value);
    }
    if (duracionMinutos.present) {
      map['duracion_minutos'] = Variable<int>(duracionMinutos.value);
    }
    if (precio.present) {
      map['precio'] = Variable<double>(precio.value);
    }
    if (activo.present) {
      map['activo'] = Variable<bool>(activo.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ServiciosCompanion(')
          ..write('id: $id, ')
          ..write('nombre: $nombre, ')
          ..write('duracionMinutos: $duracionMinutos, ')
          ..write('precio: $precio, ')
          ..write('activo: $activo')
          ..write(')'))
        .toString();
  }
}

class $CitasTable extends Citas with TableInfo<$CitasTable, Cita> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CitasTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _clienteIdMeta = const VerificationMeta(
    'clienteId',
  );
  @override
  late final GeneratedColumn<int> clienteId = GeneratedColumn<int>(
    'cliente_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES clientes (id)',
    ),
  );
  static const VerificationMeta _inicioMeta = const VerificationMeta('inicio');
  @override
  late final GeneratedColumn<DateTime> inicio = GeneratedColumn<DateTime>(
    'inicio',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _finMeta = const VerificationMeta('fin');
  @override
  late final GeneratedColumn<DateTime> fin = GeneratedColumn<DateTime>(
    'fin',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<EstadoCita, String> estado =
      GeneratedColumn<String>(
        'estado',
        aliasedName,
        false,
        check: () => estado.isIn(EstadoCita.values.map((e) => e.name)),
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: Constant(EstadoCita.programada.name),
      ).withConverter<EstadoCita>($CitasTable.$converterestado);
  static const VerificationMeta _notasMeta = const VerificationMeta('notas');
  @override
  late final GeneratedColumn<String> notas = GeneratedColumn<String>(
    'notas',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _invitadoNombreMeta = const VerificationMeta(
    'invitadoNombre',
  );
  @override
  late final GeneratedColumn<String> invitadoNombre = GeneratedColumn<String>(
    'invitado_nombre',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    clienteId,
    inicio,
    fin,
    estado,
    notas,
    invitadoNombre,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'citas';
  @override
  VerificationContext validateIntegrity(
    Insertable<Cita> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('cliente_id')) {
      context.handle(
        _clienteIdMeta,
        clienteId.isAcceptableOrUnknown(data['cliente_id']!, _clienteIdMeta),
      );
    }
    if (data.containsKey('inicio')) {
      context.handle(
        _inicioMeta,
        inicio.isAcceptableOrUnknown(data['inicio']!, _inicioMeta),
      );
    } else if (isInserting) {
      context.missing(_inicioMeta);
    }
    if (data.containsKey('fin')) {
      context.handle(
        _finMeta,
        fin.isAcceptableOrUnknown(data['fin']!, _finMeta),
      );
    } else if (isInserting) {
      context.missing(_finMeta);
    }
    if (data.containsKey('notas')) {
      context.handle(
        _notasMeta,
        notas.isAcceptableOrUnknown(data['notas']!, _notasMeta),
      );
    }
    if (data.containsKey('invitado_nombre')) {
      context.handle(
        _invitadoNombreMeta,
        invitadoNombre.isAcceptableOrUnknown(
          data['invitado_nombre']!,
          _invitadoNombreMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Cita map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Cita(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      clienteId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}cliente_id'],
      ),
      inicio: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}inicio'],
      )!,
      fin: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}fin'],
      )!,
      estado: $CitasTable.$converterestado.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}estado'],
        )!,
      ),
      notas: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notas'],
      ),
      invitadoNombre: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}invitado_nombre'],
      ),
    );
  }

  @override
  $CitasTable createAlias(String alias) {
    return $CitasTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<EstadoCita, String, String> $converterestado =
      const EnumNameConverter<EstadoCita>(EstadoCita.values);
}

class Cita extends DataClass implements Insertable<Cita> {
  final int id;
  final int? clienteId;
  final DateTime inicio;
  final DateTime fin;
  final EstadoCita estado;
  final String? notas;
  final String? invitadoNombre;
  const Cita({
    required this.id,
    this.clienteId,
    required this.inicio,
    required this.fin,
    required this.estado,
    this.notas,
    this.invitadoNombre,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    if (!nullToAbsent || clienteId != null) {
      map['cliente_id'] = Variable<int>(clienteId);
    }
    map['inicio'] = Variable<DateTime>(inicio);
    map['fin'] = Variable<DateTime>(fin);
    {
      map['estado'] = Variable<String>(
        $CitasTable.$converterestado.toSql(estado),
      );
    }
    if (!nullToAbsent || notas != null) {
      map['notas'] = Variable<String>(notas);
    }
    if (!nullToAbsent || invitadoNombre != null) {
      map['invitado_nombre'] = Variable<String>(invitadoNombre);
    }
    return map;
  }

  CitasCompanion toCompanion(bool nullToAbsent) {
    return CitasCompanion(
      id: Value(id),
      clienteId: clienteId == null && nullToAbsent
          ? const Value.absent()
          : Value(clienteId),
      inicio: Value(inicio),
      fin: Value(fin),
      estado: Value(estado),
      notas: notas == null && nullToAbsent
          ? const Value.absent()
          : Value(notas),
      invitadoNombre: invitadoNombre == null && nullToAbsent
          ? const Value.absent()
          : Value(invitadoNombre),
    );
  }

  factory Cita.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Cita(
      id: serializer.fromJson<int>(json['id']),
      clienteId: serializer.fromJson<int?>(json['clienteId']),
      inicio: serializer.fromJson<DateTime>(json['inicio']),
      fin: serializer.fromJson<DateTime>(json['fin']),
      estado: $CitasTable.$converterestado.fromJson(
        serializer.fromJson<String>(json['estado']),
      ),
      notas: serializer.fromJson<String?>(json['notas']),
      invitadoNombre: serializer.fromJson<String?>(json['invitadoNombre']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'clienteId': serializer.toJson<int?>(clienteId),
      'inicio': serializer.toJson<DateTime>(inicio),
      'fin': serializer.toJson<DateTime>(fin),
      'estado': serializer.toJson<String>(
        $CitasTable.$converterestado.toJson(estado),
      ),
      'notas': serializer.toJson<String?>(notas),
      'invitadoNombre': serializer.toJson<String?>(invitadoNombre),
    };
  }

  Cita copyWith({
    int? id,
    Value<int?> clienteId = const Value.absent(),
    DateTime? inicio,
    DateTime? fin,
    EstadoCita? estado,
    Value<String?> notas = const Value.absent(),
    Value<String?> invitadoNombre = const Value.absent(),
  }) => Cita(
    id: id ?? this.id,
    clienteId: clienteId.present ? clienteId.value : this.clienteId,
    inicio: inicio ?? this.inicio,
    fin: fin ?? this.fin,
    estado: estado ?? this.estado,
    notas: notas.present ? notas.value : this.notas,
    invitadoNombre: invitadoNombre.present
        ? invitadoNombre.value
        : this.invitadoNombre,
  );
  Cita copyWithCompanion(CitasCompanion data) {
    return Cita(
      id: data.id.present ? data.id.value : this.id,
      clienteId: data.clienteId.present ? data.clienteId.value : this.clienteId,
      inicio: data.inicio.present ? data.inicio.value : this.inicio,
      fin: data.fin.present ? data.fin.value : this.fin,
      estado: data.estado.present ? data.estado.value : this.estado,
      notas: data.notas.present ? data.notas.value : this.notas,
      invitadoNombre: data.invitadoNombre.present
          ? data.invitadoNombre.value
          : this.invitadoNombre,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Cita(')
          ..write('id: $id, ')
          ..write('clienteId: $clienteId, ')
          ..write('inicio: $inicio, ')
          ..write('fin: $fin, ')
          ..write('estado: $estado, ')
          ..write('notas: $notas, ')
          ..write('invitadoNombre: $invitadoNombre')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, clienteId, inicio, fin, estado, notas, invitadoNombre);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Cita &&
          other.id == this.id &&
          other.clienteId == this.clienteId &&
          other.inicio == this.inicio &&
          other.fin == this.fin &&
          other.estado == this.estado &&
          other.notas == this.notas &&
          other.invitadoNombre == this.invitadoNombre);
}

class CitasCompanion extends UpdateCompanion<Cita> {
  final Value<int> id;
  final Value<int?> clienteId;
  final Value<DateTime> inicio;
  final Value<DateTime> fin;
  final Value<EstadoCita> estado;
  final Value<String?> notas;
  final Value<String?> invitadoNombre;
  const CitasCompanion({
    this.id = const Value.absent(),
    this.clienteId = const Value.absent(),
    this.inicio = const Value.absent(),
    this.fin = const Value.absent(),
    this.estado = const Value.absent(),
    this.notas = const Value.absent(),
    this.invitadoNombre = const Value.absent(),
  });
  CitasCompanion.insert({
    this.id = const Value.absent(),
    this.clienteId = const Value.absent(),
    required DateTime inicio,
    required DateTime fin,
    this.estado = const Value.absent(),
    this.notas = const Value.absent(),
    this.invitadoNombre = const Value.absent(),
  }) : inicio = Value(inicio),
       fin = Value(fin);
  static Insertable<Cita> custom({
    Expression<int>? id,
    Expression<int>? clienteId,
    Expression<DateTime>? inicio,
    Expression<DateTime>? fin,
    Expression<String>? estado,
    Expression<String>? notas,
    Expression<String>? invitadoNombre,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (clienteId != null) 'cliente_id': clienteId,
      if (inicio != null) 'inicio': inicio,
      if (fin != null) 'fin': fin,
      if (estado != null) 'estado': estado,
      if (notas != null) 'notas': notas,
      if (invitadoNombre != null) 'invitado_nombre': invitadoNombre,
    });
  }

  CitasCompanion copyWith({
    Value<int>? id,
    Value<int?>? clienteId,
    Value<DateTime>? inicio,
    Value<DateTime>? fin,
    Value<EstadoCita>? estado,
    Value<String?>? notas,
    Value<String?>? invitadoNombre,
  }) {
    return CitasCompanion(
      id: id ?? this.id,
      clienteId: clienteId ?? this.clienteId,
      inicio: inicio ?? this.inicio,
      fin: fin ?? this.fin,
      estado: estado ?? this.estado,
      notas: notas ?? this.notas,
      invitadoNombre: invitadoNombre ?? this.invitadoNombre,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (clienteId.present) {
      map['cliente_id'] = Variable<int>(clienteId.value);
    }
    if (inicio.present) {
      map['inicio'] = Variable<DateTime>(inicio.value);
    }
    if (fin.present) {
      map['fin'] = Variable<DateTime>(fin.value);
    }
    if (estado.present) {
      map['estado'] = Variable<String>(
        $CitasTable.$converterestado.toSql(estado.value),
      );
    }
    if (notas.present) {
      map['notas'] = Variable<String>(notas.value);
    }
    if (invitadoNombre.present) {
      map['invitado_nombre'] = Variable<String>(invitadoNombre.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CitasCompanion(')
          ..write('id: $id, ')
          ..write('clienteId: $clienteId, ')
          ..write('inicio: $inicio, ')
          ..write('fin: $fin, ')
          ..write('estado: $estado, ')
          ..write('notas: $notas, ')
          ..write('invitadoNombre: $invitadoNombre')
          ..write(')'))
        .toString();
  }
}

class $CitaServiciosTable extends CitaServicios
    with TableInfo<$CitaServiciosTable, CitaServicio> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CitaServiciosTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _citaIdMeta = const VerificationMeta('citaId');
  @override
  late final GeneratedColumn<int> citaId = GeneratedColumn<int>(
    'cita_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES citas (id)',
    ),
  );
  static const VerificationMeta _servicioIdMeta = const VerificationMeta(
    'servicioId',
  );
  @override
  late final GeneratedColumn<int> servicioId = GeneratedColumn<int>(
    'servicio_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES servicios (id)',
    ),
  );
  static const VerificationMeta _ordenMeta = const VerificationMeta('orden');
  @override
  late final GeneratedColumn<int> orden = GeneratedColumn<int>(
    'orden',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _duracionMinutosMeta = const VerificationMeta(
    'duracionMinutos',
  );
  @override
  late final GeneratedColumn<int> duracionMinutos = GeneratedColumn<int>(
    'duracion_minutos',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _precioMeta = const VerificationMeta('precio');
  @override
  late final GeneratedColumn<double> precio = GeneratedColumn<double>(
    'precio',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    citaId,
    servicioId,
    orden,
    duracionMinutos,
    precio,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cita_servicios';
  @override
  VerificationContext validateIntegrity(
    Insertable<CitaServicio> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('cita_id')) {
      context.handle(
        _citaIdMeta,
        citaId.isAcceptableOrUnknown(data['cita_id']!, _citaIdMeta),
      );
    } else if (isInserting) {
      context.missing(_citaIdMeta);
    }
    if (data.containsKey('servicio_id')) {
      context.handle(
        _servicioIdMeta,
        servicioId.isAcceptableOrUnknown(data['servicio_id']!, _servicioIdMeta),
      );
    } else if (isInserting) {
      context.missing(_servicioIdMeta);
    }
    if (data.containsKey('orden')) {
      context.handle(
        _ordenMeta,
        orden.isAcceptableOrUnknown(data['orden']!, _ordenMeta),
      );
    } else if (isInserting) {
      context.missing(_ordenMeta);
    }
    if (data.containsKey('duracion_minutos')) {
      context.handle(
        _duracionMinutosMeta,
        duracionMinutos.isAcceptableOrUnknown(
          data['duracion_minutos']!,
          _duracionMinutosMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_duracionMinutosMeta);
    }
    if (data.containsKey('precio')) {
      context.handle(
        _precioMeta,
        precio.isAcceptableOrUnknown(data['precio']!, _precioMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {citaId, servicioId},
  ];
  @override
  CitaServicio map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CitaServicio(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      citaId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}cita_id'],
      )!,
      servicioId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}servicio_id'],
      )!,
      orden: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}orden'],
      )!,
      duracionMinutos: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duracion_minutos'],
      )!,
      precio: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}precio'],
      ),
    );
  }

  @override
  $CitaServiciosTable createAlias(String alias) {
    return $CitaServiciosTable(attachedDatabase, alias);
  }
}

class CitaServicio extends DataClass implements Insertable<CitaServicio> {
  final int id;
  final int citaId;
  final int servicioId;
  final int orden;
  final int duracionMinutos;
  final double? precio;
  const CitaServicio({
    required this.id,
    required this.citaId,
    required this.servicioId,
    required this.orden,
    required this.duracionMinutos,
    this.precio,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['cita_id'] = Variable<int>(citaId);
    map['servicio_id'] = Variable<int>(servicioId);
    map['orden'] = Variable<int>(orden);
    map['duracion_minutos'] = Variable<int>(duracionMinutos);
    if (!nullToAbsent || precio != null) {
      map['precio'] = Variable<double>(precio);
    }
    return map;
  }

  CitaServiciosCompanion toCompanion(bool nullToAbsent) {
    return CitaServiciosCompanion(
      id: Value(id),
      citaId: Value(citaId),
      servicioId: Value(servicioId),
      orden: Value(orden),
      duracionMinutos: Value(duracionMinutos),
      precio: precio == null && nullToAbsent
          ? const Value.absent()
          : Value(precio),
    );
  }

  factory CitaServicio.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CitaServicio(
      id: serializer.fromJson<int>(json['id']),
      citaId: serializer.fromJson<int>(json['citaId']),
      servicioId: serializer.fromJson<int>(json['servicioId']),
      orden: serializer.fromJson<int>(json['orden']),
      duracionMinutos: serializer.fromJson<int>(json['duracionMinutos']),
      precio: serializer.fromJson<double?>(json['precio']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'citaId': serializer.toJson<int>(citaId),
      'servicioId': serializer.toJson<int>(servicioId),
      'orden': serializer.toJson<int>(orden),
      'duracionMinutos': serializer.toJson<int>(duracionMinutos),
      'precio': serializer.toJson<double?>(precio),
    };
  }

  CitaServicio copyWith({
    int? id,
    int? citaId,
    int? servicioId,
    int? orden,
    int? duracionMinutos,
    Value<double?> precio = const Value.absent(),
  }) => CitaServicio(
    id: id ?? this.id,
    citaId: citaId ?? this.citaId,
    servicioId: servicioId ?? this.servicioId,
    orden: orden ?? this.orden,
    duracionMinutos: duracionMinutos ?? this.duracionMinutos,
    precio: precio.present ? precio.value : this.precio,
  );
  CitaServicio copyWithCompanion(CitaServiciosCompanion data) {
    return CitaServicio(
      id: data.id.present ? data.id.value : this.id,
      citaId: data.citaId.present ? data.citaId.value : this.citaId,
      servicioId: data.servicioId.present
          ? data.servicioId.value
          : this.servicioId,
      orden: data.orden.present ? data.orden.value : this.orden,
      duracionMinutos: data.duracionMinutos.present
          ? data.duracionMinutos.value
          : this.duracionMinutos,
      precio: data.precio.present ? data.precio.value : this.precio,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CitaServicio(')
          ..write('id: $id, ')
          ..write('citaId: $citaId, ')
          ..write('servicioId: $servicioId, ')
          ..write('orden: $orden, ')
          ..write('duracionMinutos: $duracionMinutos, ')
          ..write('precio: $precio')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, citaId, servicioId, orden, duracionMinutos, precio);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CitaServicio &&
          other.id == this.id &&
          other.citaId == this.citaId &&
          other.servicioId == this.servicioId &&
          other.orden == this.orden &&
          other.duracionMinutos == this.duracionMinutos &&
          other.precio == this.precio);
}

class CitaServiciosCompanion extends UpdateCompanion<CitaServicio> {
  final Value<int> id;
  final Value<int> citaId;
  final Value<int> servicioId;
  final Value<int> orden;
  final Value<int> duracionMinutos;
  final Value<double?> precio;
  const CitaServiciosCompanion({
    this.id = const Value.absent(),
    this.citaId = const Value.absent(),
    this.servicioId = const Value.absent(),
    this.orden = const Value.absent(),
    this.duracionMinutos = const Value.absent(),
    this.precio = const Value.absent(),
  });
  CitaServiciosCompanion.insert({
    this.id = const Value.absent(),
    required int citaId,
    required int servicioId,
    required int orden,
    required int duracionMinutos,
    this.precio = const Value.absent(),
  }) : citaId = Value(citaId),
       servicioId = Value(servicioId),
       orden = Value(orden),
       duracionMinutos = Value(duracionMinutos);
  static Insertable<CitaServicio> custom({
    Expression<int>? id,
    Expression<int>? citaId,
    Expression<int>? servicioId,
    Expression<int>? orden,
    Expression<int>? duracionMinutos,
    Expression<double>? precio,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (citaId != null) 'cita_id': citaId,
      if (servicioId != null) 'servicio_id': servicioId,
      if (orden != null) 'orden': orden,
      if (duracionMinutos != null) 'duracion_minutos': duracionMinutos,
      if (precio != null) 'precio': precio,
    });
  }

  CitaServiciosCompanion copyWith({
    Value<int>? id,
    Value<int>? citaId,
    Value<int>? servicioId,
    Value<int>? orden,
    Value<int>? duracionMinutos,
    Value<double?>? precio,
  }) {
    return CitaServiciosCompanion(
      id: id ?? this.id,
      citaId: citaId ?? this.citaId,
      servicioId: servicioId ?? this.servicioId,
      orden: orden ?? this.orden,
      duracionMinutos: duracionMinutos ?? this.duracionMinutos,
      precio: precio ?? this.precio,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (citaId.present) {
      map['cita_id'] = Variable<int>(citaId.value);
    }
    if (servicioId.present) {
      map['servicio_id'] = Variable<int>(servicioId.value);
    }
    if (orden.present) {
      map['orden'] = Variable<int>(orden.value);
    }
    if (duracionMinutos.present) {
      map['duracion_minutos'] = Variable<int>(duracionMinutos.value);
    }
    if (precio.present) {
      map['precio'] = Variable<double>(precio.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CitaServiciosCompanion(')
          ..write('id: $id, ')
          ..write('citaId: $citaId, ')
          ..write('servicioId: $servicioId, ')
          ..write('orden: $orden, ')
          ..write('duracionMinutos: $duracionMinutos, ')
          ..write('precio: $precio')
          ..write(')'))
        .toString();
  }
}

class $CitaAdjuntosTable extends CitaAdjuntos
    with TableInfo<$CitaAdjuntosTable, CitaAdjunto> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CitaAdjuntosTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _citaIdMeta = const VerificationMeta('citaId');
  @override
  late final GeneratedColumn<int> citaId = GeneratedColumn<int>(
    'cita_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES citas (id)',
    ),
  );
  static const VerificationMeta _archivoMeta = const VerificationMeta(
    'archivo',
  );
  @override
  late final GeneratedColumn<String> archivo = GeneratedColumn<String>(
    'archivo',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _creadoElMeta = const VerificationMeta(
    'creadoEl',
  );
  @override
  late final GeneratedColumn<DateTime> creadoEl = GeneratedColumn<DateTime>(
    'creado_el',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, citaId, archivo, creadoEl];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cita_adjuntos';
  @override
  VerificationContext validateIntegrity(
    Insertable<CitaAdjunto> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('cita_id')) {
      context.handle(
        _citaIdMeta,
        citaId.isAcceptableOrUnknown(data['cita_id']!, _citaIdMeta),
      );
    } else if (isInserting) {
      context.missing(_citaIdMeta);
    }
    if (data.containsKey('archivo')) {
      context.handle(
        _archivoMeta,
        archivo.isAcceptableOrUnknown(data['archivo']!, _archivoMeta),
      );
    } else if (isInserting) {
      context.missing(_archivoMeta);
    }
    if (data.containsKey('creado_el')) {
      context.handle(
        _creadoElMeta,
        creadoEl.isAcceptableOrUnknown(data['creado_el']!, _creadoElMeta),
      );
    } else if (isInserting) {
      context.missing(_creadoElMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CitaAdjunto map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CitaAdjunto(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      citaId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}cita_id'],
      )!,
      archivo: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}archivo'],
      )!,
      creadoEl: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}creado_el'],
      )!,
    );
  }

  @override
  $CitaAdjuntosTable createAlias(String alias) {
    return $CitaAdjuntosTable(attachedDatabase, alias);
  }
}

class CitaAdjunto extends DataClass implements Insertable<CitaAdjunto> {
  final int id;
  final int citaId;
  final String archivo;
  final DateTime creadoEl;
  const CitaAdjunto({
    required this.id,
    required this.citaId,
    required this.archivo,
    required this.creadoEl,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['cita_id'] = Variable<int>(citaId);
    map['archivo'] = Variable<String>(archivo);
    map['creado_el'] = Variable<DateTime>(creadoEl);
    return map;
  }

  CitaAdjuntosCompanion toCompanion(bool nullToAbsent) {
    return CitaAdjuntosCompanion(
      id: Value(id),
      citaId: Value(citaId),
      archivo: Value(archivo),
      creadoEl: Value(creadoEl),
    );
  }

  factory CitaAdjunto.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CitaAdjunto(
      id: serializer.fromJson<int>(json['id']),
      citaId: serializer.fromJson<int>(json['citaId']),
      archivo: serializer.fromJson<String>(json['archivo']),
      creadoEl: serializer.fromJson<DateTime>(json['creadoEl']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'citaId': serializer.toJson<int>(citaId),
      'archivo': serializer.toJson<String>(archivo),
      'creadoEl': serializer.toJson<DateTime>(creadoEl),
    };
  }

  CitaAdjunto copyWith({
    int? id,
    int? citaId,
    String? archivo,
    DateTime? creadoEl,
  }) => CitaAdjunto(
    id: id ?? this.id,
    citaId: citaId ?? this.citaId,
    archivo: archivo ?? this.archivo,
    creadoEl: creadoEl ?? this.creadoEl,
  );
  CitaAdjunto copyWithCompanion(CitaAdjuntosCompanion data) {
    return CitaAdjunto(
      id: data.id.present ? data.id.value : this.id,
      citaId: data.citaId.present ? data.citaId.value : this.citaId,
      archivo: data.archivo.present ? data.archivo.value : this.archivo,
      creadoEl: data.creadoEl.present ? data.creadoEl.value : this.creadoEl,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CitaAdjunto(')
          ..write('id: $id, ')
          ..write('citaId: $citaId, ')
          ..write('archivo: $archivo, ')
          ..write('creadoEl: $creadoEl')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, citaId, archivo, creadoEl);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CitaAdjunto &&
          other.id == this.id &&
          other.citaId == this.citaId &&
          other.archivo == this.archivo &&
          other.creadoEl == this.creadoEl);
}

class CitaAdjuntosCompanion extends UpdateCompanion<CitaAdjunto> {
  final Value<int> id;
  final Value<int> citaId;
  final Value<String> archivo;
  final Value<DateTime> creadoEl;
  const CitaAdjuntosCompanion({
    this.id = const Value.absent(),
    this.citaId = const Value.absent(),
    this.archivo = const Value.absent(),
    this.creadoEl = const Value.absent(),
  });
  CitaAdjuntosCompanion.insert({
    this.id = const Value.absent(),
    required int citaId,
    required String archivo,
    required DateTime creadoEl,
  }) : citaId = Value(citaId),
       archivo = Value(archivo),
       creadoEl = Value(creadoEl);
  static Insertable<CitaAdjunto> custom({
    Expression<int>? id,
    Expression<int>? citaId,
    Expression<String>? archivo,
    Expression<DateTime>? creadoEl,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (citaId != null) 'cita_id': citaId,
      if (archivo != null) 'archivo': archivo,
      if (creadoEl != null) 'creado_el': creadoEl,
    });
  }

  CitaAdjuntosCompanion copyWith({
    Value<int>? id,
    Value<int>? citaId,
    Value<String>? archivo,
    Value<DateTime>? creadoEl,
  }) {
    return CitaAdjuntosCompanion(
      id: id ?? this.id,
      citaId: citaId ?? this.citaId,
      archivo: archivo ?? this.archivo,
      creadoEl: creadoEl ?? this.creadoEl,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (citaId.present) {
      map['cita_id'] = Variable<int>(citaId.value);
    }
    if (archivo.present) {
      map['archivo'] = Variable<String>(archivo.value);
    }
    if (creadoEl.present) {
      map['creado_el'] = Variable<DateTime>(creadoEl.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CitaAdjuntosCompanion(')
          ..write('id: $id, ')
          ..write('citaId: $citaId, ')
          ..write('archivo: $archivo, ')
          ..write('creadoEl: $creadoEl')
          ..write(')'))
        .toString();
  }
}

class $HorariosBaseTable extends HorariosBase
    with TableInfo<$HorariosBaseTable, HorarioDia> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $HorariosBaseTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _diaSemanaMeta = const VerificationMeta(
    'diaSemana',
  );
  @override
  late final GeneratedColumn<int> diaSemana = GeneratedColumn<int>(
    'dia_semana',
    aliasedName,
    false,
    check: () => ComparableExpr(diaSemana).isBetweenValues(1, 7),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _horaInicioMinutosMeta = const VerificationMeta(
    'horaInicioMinutos',
  );
  @override
  late final GeneratedColumn<int> horaInicioMinutos = GeneratedColumn<int>(
    'hora_inicio_minutos',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _horaFinMinutosMeta = const VerificationMeta(
    'horaFinMinutos',
  );
  @override
  late final GeneratedColumn<int> horaFinMinutos = GeneratedColumn<int>(
    'hora_fin_minutos',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _abiertoMeta = const VerificationMeta(
    'abierto',
  );
  @override
  late final GeneratedColumn<bool> abierto = GeneratedColumn<bool>(
    'abierto',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("abierto" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    diaSemana,
    horaInicioMinutos,
    horaFinMinutos,
    abierto,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'horarios_base';
  @override
  VerificationContext validateIntegrity(
    Insertable<HorarioDia> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('dia_semana')) {
      context.handle(
        _diaSemanaMeta,
        diaSemana.isAcceptableOrUnknown(data['dia_semana']!, _diaSemanaMeta),
      );
    } else if (isInserting) {
      context.missing(_diaSemanaMeta);
    }
    if (data.containsKey('hora_inicio_minutos')) {
      context.handle(
        _horaInicioMinutosMeta,
        horaInicioMinutos.isAcceptableOrUnknown(
          data['hora_inicio_minutos']!,
          _horaInicioMinutosMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_horaInicioMinutosMeta);
    }
    if (data.containsKey('hora_fin_minutos')) {
      context.handle(
        _horaFinMinutosMeta,
        horaFinMinutos.isAcceptableOrUnknown(
          data['hora_fin_minutos']!,
          _horaFinMinutosMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_horaFinMinutosMeta);
    }
    if (data.containsKey('abierto')) {
      context.handle(
        _abiertoMeta,
        abierto.isAcceptableOrUnknown(data['abierto']!, _abiertoMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  HorarioDia map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return HorarioDia(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      diaSemana: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dia_semana'],
      )!,
      horaInicioMinutos: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}hora_inicio_minutos'],
      )!,
      horaFinMinutos: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}hora_fin_minutos'],
      )!,
      abierto: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}abierto'],
      )!,
    );
  }

  @override
  $HorariosBaseTable createAlias(String alias) {
    return $HorariosBaseTable(attachedDatabase, alias);
  }
}

class HorarioDia extends DataClass implements Insertable<HorarioDia> {
  final int id;
  final int diaSemana;
  final int horaInicioMinutos;
  final int horaFinMinutos;
  final bool abierto;
  const HorarioDia({
    required this.id,
    required this.diaSemana,
    required this.horaInicioMinutos,
    required this.horaFinMinutos,
    required this.abierto,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['dia_semana'] = Variable<int>(diaSemana);
    map['hora_inicio_minutos'] = Variable<int>(horaInicioMinutos);
    map['hora_fin_minutos'] = Variable<int>(horaFinMinutos);
    map['abierto'] = Variable<bool>(abierto);
    return map;
  }

  HorariosBaseCompanion toCompanion(bool nullToAbsent) {
    return HorariosBaseCompanion(
      id: Value(id),
      diaSemana: Value(diaSemana),
      horaInicioMinutos: Value(horaInicioMinutos),
      horaFinMinutos: Value(horaFinMinutos),
      abierto: Value(abierto),
    );
  }

  factory HorarioDia.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return HorarioDia(
      id: serializer.fromJson<int>(json['id']),
      diaSemana: serializer.fromJson<int>(json['diaSemana']),
      horaInicioMinutos: serializer.fromJson<int>(json['horaInicioMinutos']),
      horaFinMinutos: serializer.fromJson<int>(json['horaFinMinutos']),
      abierto: serializer.fromJson<bool>(json['abierto']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'diaSemana': serializer.toJson<int>(diaSemana),
      'horaInicioMinutos': serializer.toJson<int>(horaInicioMinutos),
      'horaFinMinutos': serializer.toJson<int>(horaFinMinutos),
      'abierto': serializer.toJson<bool>(abierto),
    };
  }

  HorarioDia copyWith({
    int? id,
    int? diaSemana,
    int? horaInicioMinutos,
    int? horaFinMinutos,
    bool? abierto,
  }) => HorarioDia(
    id: id ?? this.id,
    diaSemana: diaSemana ?? this.diaSemana,
    horaInicioMinutos: horaInicioMinutos ?? this.horaInicioMinutos,
    horaFinMinutos: horaFinMinutos ?? this.horaFinMinutos,
    abierto: abierto ?? this.abierto,
  );
  HorarioDia copyWithCompanion(HorariosBaseCompanion data) {
    return HorarioDia(
      id: data.id.present ? data.id.value : this.id,
      diaSemana: data.diaSemana.present ? data.diaSemana.value : this.diaSemana,
      horaInicioMinutos: data.horaInicioMinutos.present
          ? data.horaInicioMinutos.value
          : this.horaInicioMinutos,
      horaFinMinutos: data.horaFinMinutos.present
          ? data.horaFinMinutos.value
          : this.horaFinMinutos,
      abierto: data.abierto.present ? data.abierto.value : this.abierto,
    );
  }

  @override
  String toString() {
    return (StringBuffer('HorarioDia(')
          ..write('id: $id, ')
          ..write('diaSemana: $diaSemana, ')
          ..write('horaInicioMinutos: $horaInicioMinutos, ')
          ..write('horaFinMinutos: $horaFinMinutos, ')
          ..write('abierto: $abierto')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, diaSemana, horaInicioMinutos, horaFinMinutos, abierto);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is HorarioDia &&
          other.id == this.id &&
          other.diaSemana == this.diaSemana &&
          other.horaInicioMinutos == this.horaInicioMinutos &&
          other.horaFinMinutos == this.horaFinMinutos &&
          other.abierto == this.abierto);
}

class HorariosBaseCompanion extends UpdateCompanion<HorarioDia> {
  final Value<int> id;
  final Value<int> diaSemana;
  final Value<int> horaInicioMinutos;
  final Value<int> horaFinMinutos;
  final Value<bool> abierto;
  const HorariosBaseCompanion({
    this.id = const Value.absent(),
    this.diaSemana = const Value.absent(),
    this.horaInicioMinutos = const Value.absent(),
    this.horaFinMinutos = const Value.absent(),
    this.abierto = const Value.absent(),
  });
  HorariosBaseCompanion.insert({
    this.id = const Value.absent(),
    required int diaSemana,
    required int horaInicioMinutos,
    required int horaFinMinutos,
    this.abierto = const Value.absent(),
  }) : diaSemana = Value(diaSemana),
       horaInicioMinutos = Value(horaInicioMinutos),
       horaFinMinutos = Value(horaFinMinutos);
  static Insertable<HorarioDia> custom({
    Expression<int>? id,
    Expression<int>? diaSemana,
    Expression<int>? horaInicioMinutos,
    Expression<int>? horaFinMinutos,
    Expression<bool>? abierto,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (diaSemana != null) 'dia_semana': diaSemana,
      if (horaInicioMinutos != null) 'hora_inicio_minutos': horaInicioMinutos,
      if (horaFinMinutos != null) 'hora_fin_minutos': horaFinMinutos,
      if (abierto != null) 'abierto': abierto,
    });
  }

  HorariosBaseCompanion copyWith({
    Value<int>? id,
    Value<int>? diaSemana,
    Value<int>? horaInicioMinutos,
    Value<int>? horaFinMinutos,
    Value<bool>? abierto,
  }) {
    return HorariosBaseCompanion(
      id: id ?? this.id,
      diaSemana: diaSemana ?? this.diaSemana,
      horaInicioMinutos: horaInicioMinutos ?? this.horaInicioMinutos,
      horaFinMinutos: horaFinMinutos ?? this.horaFinMinutos,
      abierto: abierto ?? this.abierto,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (diaSemana.present) {
      map['dia_semana'] = Variable<int>(diaSemana.value);
    }
    if (horaInicioMinutos.present) {
      map['hora_inicio_minutos'] = Variable<int>(horaInicioMinutos.value);
    }
    if (horaFinMinutos.present) {
      map['hora_fin_minutos'] = Variable<int>(horaFinMinutos.value);
    }
    if (abierto.present) {
      map['abierto'] = Variable<bool>(abierto.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('HorariosBaseCompanion(')
          ..write('id: $id, ')
          ..write('diaSemana: $diaSemana, ')
          ..write('horaInicioMinutos: $horaInicioMinutos, ')
          ..write('horaFinMinutos: $horaFinMinutos, ')
          ..write('abierto: $abierto')
          ..write(')'))
        .toString();
  }
}

class $BloqueosTable extends Bloqueos with TableInfo<$BloqueosTable, Bloqueo> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BloqueosTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _inicioMeta = const VerificationMeta('inicio');
  @override
  late final GeneratedColumn<DateTime> inicio = GeneratedColumn<DateTime>(
    'inicio',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _finMeta = const VerificationMeta('fin');
  @override
  late final GeneratedColumn<DateTime> fin = GeneratedColumn<DateTime>(
    'fin',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _motivoMeta = const VerificationMeta('motivo');
  @override
  late final GeneratedColumn<String> motivo = GeneratedColumn<String>(
    'motivo',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _serieIdMeta = const VerificationMeta(
    'serieId',
  );
  @override
  late final GeneratedColumn<String> serieId = GeneratedColumn<String>(
    'serie_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _todoElDiaMeta = const VerificationMeta(
    'todoElDia',
  );
  @override
  late final GeneratedColumn<bool> todoElDia = GeneratedColumn<bool>(
    'todo_el_dia',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("todo_el_dia" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    inicio,
    fin,
    motivo,
    serieId,
    todoElDia,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'bloqueos';
  @override
  VerificationContext validateIntegrity(
    Insertable<Bloqueo> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('inicio')) {
      context.handle(
        _inicioMeta,
        inicio.isAcceptableOrUnknown(data['inicio']!, _inicioMeta),
      );
    } else if (isInserting) {
      context.missing(_inicioMeta);
    }
    if (data.containsKey('fin')) {
      context.handle(
        _finMeta,
        fin.isAcceptableOrUnknown(data['fin']!, _finMeta),
      );
    } else if (isInserting) {
      context.missing(_finMeta);
    }
    if (data.containsKey('motivo')) {
      context.handle(
        _motivoMeta,
        motivo.isAcceptableOrUnknown(data['motivo']!, _motivoMeta),
      );
    }
    if (data.containsKey('serie_id')) {
      context.handle(
        _serieIdMeta,
        serieId.isAcceptableOrUnknown(data['serie_id']!, _serieIdMeta),
      );
    }
    if (data.containsKey('todo_el_dia')) {
      context.handle(
        _todoElDiaMeta,
        todoElDia.isAcceptableOrUnknown(data['todo_el_dia']!, _todoElDiaMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Bloqueo map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Bloqueo(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      inicio: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}inicio'],
      )!,
      fin: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}fin'],
      )!,
      motivo: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}motivo'],
      ),
      serieId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}serie_id'],
      ),
      todoElDia: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}todo_el_dia'],
      )!,
    );
  }

  @override
  $BloqueosTable createAlias(String alias) {
    return $BloqueosTable(attachedDatabase, alias);
  }
}

class Bloqueo extends DataClass implements Insertable<Bloqueo> {
  final int id;
  final DateTime inicio;
  final DateTime fin;
  final String? motivo;
  final String? serieId;
  final bool todoElDia;
  const Bloqueo({
    required this.id,
    required this.inicio,
    required this.fin,
    this.motivo,
    this.serieId,
    required this.todoElDia,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['inicio'] = Variable<DateTime>(inicio);
    map['fin'] = Variable<DateTime>(fin);
    if (!nullToAbsent || motivo != null) {
      map['motivo'] = Variable<String>(motivo);
    }
    if (!nullToAbsent || serieId != null) {
      map['serie_id'] = Variable<String>(serieId);
    }
    map['todo_el_dia'] = Variable<bool>(todoElDia);
    return map;
  }

  BloqueosCompanion toCompanion(bool nullToAbsent) {
    return BloqueosCompanion(
      id: Value(id),
      inicio: Value(inicio),
      fin: Value(fin),
      motivo: motivo == null && nullToAbsent
          ? const Value.absent()
          : Value(motivo),
      serieId: serieId == null && nullToAbsent
          ? const Value.absent()
          : Value(serieId),
      todoElDia: Value(todoElDia),
    );
  }

  factory Bloqueo.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Bloqueo(
      id: serializer.fromJson<int>(json['id']),
      inicio: serializer.fromJson<DateTime>(json['inicio']),
      fin: serializer.fromJson<DateTime>(json['fin']),
      motivo: serializer.fromJson<String?>(json['motivo']),
      serieId: serializer.fromJson<String?>(json['serieId']),
      todoElDia: serializer.fromJson<bool>(json['todoElDia']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'inicio': serializer.toJson<DateTime>(inicio),
      'fin': serializer.toJson<DateTime>(fin),
      'motivo': serializer.toJson<String?>(motivo),
      'serieId': serializer.toJson<String?>(serieId),
      'todoElDia': serializer.toJson<bool>(todoElDia),
    };
  }

  Bloqueo copyWith({
    int? id,
    DateTime? inicio,
    DateTime? fin,
    Value<String?> motivo = const Value.absent(),
    Value<String?> serieId = const Value.absent(),
    bool? todoElDia,
  }) => Bloqueo(
    id: id ?? this.id,
    inicio: inicio ?? this.inicio,
    fin: fin ?? this.fin,
    motivo: motivo.present ? motivo.value : this.motivo,
    serieId: serieId.present ? serieId.value : this.serieId,
    todoElDia: todoElDia ?? this.todoElDia,
  );
  Bloqueo copyWithCompanion(BloqueosCompanion data) {
    return Bloqueo(
      id: data.id.present ? data.id.value : this.id,
      inicio: data.inicio.present ? data.inicio.value : this.inicio,
      fin: data.fin.present ? data.fin.value : this.fin,
      motivo: data.motivo.present ? data.motivo.value : this.motivo,
      serieId: data.serieId.present ? data.serieId.value : this.serieId,
      todoElDia: data.todoElDia.present ? data.todoElDia.value : this.todoElDia,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Bloqueo(')
          ..write('id: $id, ')
          ..write('inicio: $inicio, ')
          ..write('fin: $fin, ')
          ..write('motivo: $motivo, ')
          ..write('serieId: $serieId, ')
          ..write('todoElDia: $todoElDia')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, inicio, fin, motivo, serieId, todoElDia);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Bloqueo &&
          other.id == this.id &&
          other.inicio == this.inicio &&
          other.fin == this.fin &&
          other.motivo == this.motivo &&
          other.serieId == this.serieId &&
          other.todoElDia == this.todoElDia);
}

class BloqueosCompanion extends UpdateCompanion<Bloqueo> {
  final Value<int> id;
  final Value<DateTime> inicio;
  final Value<DateTime> fin;
  final Value<String?> motivo;
  final Value<String?> serieId;
  final Value<bool> todoElDia;
  const BloqueosCompanion({
    this.id = const Value.absent(),
    this.inicio = const Value.absent(),
    this.fin = const Value.absent(),
    this.motivo = const Value.absent(),
    this.serieId = const Value.absent(),
    this.todoElDia = const Value.absent(),
  });
  BloqueosCompanion.insert({
    this.id = const Value.absent(),
    required DateTime inicio,
    required DateTime fin,
    this.motivo = const Value.absent(),
    this.serieId = const Value.absent(),
    this.todoElDia = const Value.absent(),
  }) : inicio = Value(inicio),
       fin = Value(fin);
  static Insertable<Bloqueo> custom({
    Expression<int>? id,
    Expression<DateTime>? inicio,
    Expression<DateTime>? fin,
    Expression<String>? motivo,
    Expression<String>? serieId,
    Expression<bool>? todoElDia,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (inicio != null) 'inicio': inicio,
      if (fin != null) 'fin': fin,
      if (motivo != null) 'motivo': motivo,
      if (serieId != null) 'serie_id': serieId,
      if (todoElDia != null) 'todo_el_dia': todoElDia,
    });
  }

  BloqueosCompanion copyWith({
    Value<int>? id,
    Value<DateTime>? inicio,
    Value<DateTime>? fin,
    Value<String?>? motivo,
    Value<String?>? serieId,
    Value<bool>? todoElDia,
  }) {
    return BloqueosCompanion(
      id: id ?? this.id,
      inicio: inicio ?? this.inicio,
      fin: fin ?? this.fin,
      motivo: motivo ?? this.motivo,
      serieId: serieId ?? this.serieId,
      todoElDia: todoElDia ?? this.todoElDia,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (inicio.present) {
      map['inicio'] = Variable<DateTime>(inicio.value);
    }
    if (fin.present) {
      map['fin'] = Variable<DateTime>(fin.value);
    }
    if (motivo.present) {
      map['motivo'] = Variable<String>(motivo.value);
    }
    if (serieId.present) {
      map['serie_id'] = Variable<String>(serieId.value);
    }
    if (todoElDia.present) {
      map['todo_el_dia'] = Variable<bool>(todoElDia.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BloqueosCompanion(')
          ..write('id: $id, ')
          ..write('inicio: $inicio, ')
          ..write('fin: $fin, ')
          ..write('motivo: $motivo, ')
          ..write('serieId: $serieId, ')
          ..write('todoElDia: $todoElDia')
          ..write(')'))
        .toString();
  }
}

class $PremiosTable extends Premios with TableInfo<$PremiosTable, Premio> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PremiosTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _clienteIdMeta = const VerificationMeta(
    'clienteId',
  );
  @override
  late final GeneratedColumn<int> clienteId = GeneratedColumn<int>(
    'cliente_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES clientes (id)',
    ),
  );
  static const VerificationMeta _promocionIdMeta = const VerificationMeta(
    'promocionId',
  );
  @override
  late final GeneratedColumn<int> promocionId = GeneratedColumn<int>(
    'promocion_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES promociones (id)',
    ),
  );
  static const VerificationMeta _ganadoElMeta = const VerificationMeta(
    'ganadoEl',
  );
  @override
  late final GeneratedColumn<DateTime> ganadoEl = GeneratedColumn<DateTime>(
    'ganado_el',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _citaGanadaIdMeta = const VerificationMeta(
    'citaGanadaId',
  );
  @override
  late final GeneratedColumn<int> citaGanadaId = GeneratedColumn<int>(
    'cita_ganada_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES citas (id)',
    ),
  );
  static const VerificationMeta _cicloDesdeAnteriorMeta =
      const VerificationMeta('cicloDesdeAnterior');
  @override
  late final GeneratedColumn<DateTime> cicloDesdeAnterior =
      GeneratedColumn<DateTime>(
        'ciclo_desde_anterior',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _reclamadoElMeta = const VerificationMeta(
    'reclamadoEl',
  );
  @override
  late final GeneratedColumn<DateTime> reclamadoEl = GeneratedColumn<DateTime>(
    'reclamado_el',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _citaReclamoIdMeta = const VerificationMeta(
    'citaReclamoId',
  );
  @override
  late final GeneratedColumn<int> citaReclamoId = GeneratedColumn<int>(
    'cita_reclamo_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'UNIQUE REFERENCES citas (id)',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    clienteId,
    promocionId,
    ganadoEl,
    citaGanadaId,
    cicloDesdeAnterior,
    reclamadoEl,
    citaReclamoId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'premios';
  @override
  VerificationContext validateIntegrity(
    Insertable<Premio> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('cliente_id')) {
      context.handle(
        _clienteIdMeta,
        clienteId.isAcceptableOrUnknown(data['cliente_id']!, _clienteIdMeta),
      );
    } else if (isInserting) {
      context.missing(_clienteIdMeta);
    }
    if (data.containsKey('promocion_id')) {
      context.handle(
        _promocionIdMeta,
        promocionId.isAcceptableOrUnknown(
          data['promocion_id']!,
          _promocionIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_promocionIdMeta);
    }
    if (data.containsKey('ganado_el')) {
      context.handle(
        _ganadoElMeta,
        ganadoEl.isAcceptableOrUnknown(data['ganado_el']!, _ganadoElMeta),
      );
    } else if (isInserting) {
      context.missing(_ganadoElMeta);
    }
    if (data.containsKey('cita_ganada_id')) {
      context.handle(
        _citaGanadaIdMeta,
        citaGanadaId.isAcceptableOrUnknown(
          data['cita_ganada_id']!,
          _citaGanadaIdMeta,
        ),
      );
    }
    if (data.containsKey('ciclo_desde_anterior')) {
      context.handle(
        _cicloDesdeAnteriorMeta,
        cicloDesdeAnterior.isAcceptableOrUnknown(
          data['ciclo_desde_anterior']!,
          _cicloDesdeAnteriorMeta,
        ),
      );
    }
    if (data.containsKey('reclamado_el')) {
      context.handle(
        _reclamadoElMeta,
        reclamadoEl.isAcceptableOrUnknown(
          data['reclamado_el']!,
          _reclamadoElMeta,
        ),
      );
    }
    if (data.containsKey('cita_reclamo_id')) {
      context.handle(
        _citaReclamoIdMeta,
        citaReclamoId.isAcceptableOrUnknown(
          data['cita_reclamo_id']!,
          _citaReclamoIdMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Premio map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Premio(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      clienteId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}cliente_id'],
      )!,
      promocionId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}promocion_id'],
      )!,
      ganadoEl: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}ganado_el'],
      )!,
      citaGanadaId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}cita_ganada_id'],
      ),
      cicloDesdeAnterior: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}ciclo_desde_anterior'],
      ),
      reclamadoEl: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}reclamado_el'],
      ),
      citaReclamoId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}cita_reclamo_id'],
      ),
    );
  }

  @override
  $PremiosTable createAlias(String alias) {
    return $PremiosTable(attachedDatabase, alias);
  }
}

class Premio extends DataClass implements Insertable<Premio> {
  final int id;
  final int clienteId;
  final int promocionId;
  final DateTime ganadoEl;
  final int? citaGanadaId;
  final DateTime? cicloDesdeAnterior;
  final DateTime? reclamadoEl;
  final int? citaReclamoId;
  const Premio({
    required this.id,
    required this.clienteId,
    required this.promocionId,
    required this.ganadoEl,
    this.citaGanadaId,
    this.cicloDesdeAnterior,
    this.reclamadoEl,
    this.citaReclamoId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['cliente_id'] = Variable<int>(clienteId);
    map['promocion_id'] = Variable<int>(promocionId);
    map['ganado_el'] = Variable<DateTime>(ganadoEl);
    if (!nullToAbsent || citaGanadaId != null) {
      map['cita_ganada_id'] = Variable<int>(citaGanadaId);
    }
    if (!nullToAbsent || cicloDesdeAnterior != null) {
      map['ciclo_desde_anterior'] = Variable<DateTime>(cicloDesdeAnterior);
    }
    if (!nullToAbsent || reclamadoEl != null) {
      map['reclamado_el'] = Variable<DateTime>(reclamadoEl);
    }
    if (!nullToAbsent || citaReclamoId != null) {
      map['cita_reclamo_id'] = Variable<int>(citaReclamoId);
    }
    return map;
  }

  PremiosCompanion toCompanion(bool nullToAbsent) {
    return PremiosCompanion(
      id: Value(id),
      clienteId: Value(clienteId),
      promocionId: Value(promocionId),
      ganadoEl: Value(ganadoEl),
      citaGanadaId: citaGanadaId == null && nullToAbsent
          ? const Value.absent()
          : Value(citaGanadaId),
      cicloDesdeAnterior: cicloDesdeAnterior == null && nullToAbsent
          ? const Value.absent()
          : Value(cicloDesdeAnterior),
      reclamadoEl: reclamadoEl == null && nullToAbsent
          ? const Value.absent()
          : Value(reclamadoEl),
      citaReclamoId: citaReclamoId == null && nullToAbsent
          ? const Value.absent()
          : Value(citaReclamoId),
    );
  }

  factory Premio.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Premio(
      id: serializer.fromJson<int>(json['id']),
      clienteId: serializer.fromJson<int>(json['clienteId']),
      promocionId: serializer.fromJson<int>(json['promocionId']),
      ganadoEl: serializer.fromJson<DateTime>(json['ganadoEl']),
      citaGanadaId: serializer.fromJson<int?>(json['citaGanadaId']),
      cicloDesdeAnterior: serializer.fromJson<DateTime?>(
        json['cicloDesdeAnterior'],
      ),
      reclamadoEl: serializer.fromJson<DateTime?>(json['reclamadoEl']),
      citaReclamoId: serializer.fromJson<int?>(json['citaReclamoId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'clienteId': serializer.toJson<int>(clienteId),
      'promocionId': serializer.toJson<int>(promocionId),
      'ganadoEl': serializer.toJson<DateTime>(ganadoEl),
      'citaGanadaId': serializer.toJson<int?>(citaGanadaId),
      'cicloDesdeAnterior': serializer.toJson<DateTime?>(cicloDesdeAnterior),
      'reclamadoEl': serializer.toJson<DateTime?>(reclamadoEl),
      'citaReclamoId': serializer.toJson<int?>(citaReclamoId),
    };
  }

  Premio copyWith({
    int? id,
    int? clienteId,
    int? promocionId,
    DateTime? ganadoEl,
    Value<int?> citaGanadaId = const Value.absent(),
    Value<DateTime?> cicloDesdeAnterior = const Value.absent(),
    Value<DateTime?> reclamadoEl = const Value.absent(),
    Value<int?> citaReclamoId = const Value.absent(),
  }) => Premio(
    id: id ?? this.id,
    clienteId: clienteId ?? this.clienteId,
    promocionId: promocionId ?? this.promocionId,
    ganadoEl: ganadoEl ?? this.ganadoEl,
    citaGanadaId: citaGanadaId.present ? citaGanadaId.value : this.citaGanadaId,
    cicloDesdeAnterior: cicloDesdeAnterior.present
        ? cicloDesdeAnterior.value
        : this.cicloDesdeAnterior,
    reclamadoEl: reclamadoEl.present ? reclamadoEl.value : this.reclamadoEl,
    citaReclamoId: citaReclamoId.present
        ? citaReclamoId.value
        : this.citaReclamoId,
  );
  Premio copyWithCompanion(PremiosCompanion data) {
    return Premio(
      id: data.id.present ? data.id.value : this.id,
      clienteId: data.clienteId.present ? data.clienteId.value : this.clienteId,
      promocionId: data.promocionId.present
          ? data.promocionId.value
          : this.promocionId,
      ganadoEl: data.ganadoEl.present ? data.ganadoEl.value : this.ganadoEl,
      citaGanadaId: data.citaGanadaId.present
          ? data.citaGanadaId.value
          : this.citaGanadaId,
      cicloDesdeAnterior: data.cicloDesdeAnterior.present
          ? data.cicloDesdeAnterior.value
          : this.cicloDesdeAnterior,
      reclamadoEl: data.reclamadoEl.present
          ? data.reclamadoEl.value
          : this.reclamadoEl,
      citaReclamoId: data.citaReclamoId.present
          ? data.citaReclamoId.value
          : this.citaReclamoId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Premio(')
          ..write('id: $id, ')
          ..write('clienteId: $clienteId, ')
          ..write('promocionId: $promocionId, ')
          ..write('ganadoEl: $ganadoEl, ')
          ..write('citaGanadaId: $citaGanadaId, ')
          ..write('cicloDesdeAnterior: $cicloDesdeAnterior, ')
          ..write('reclamadoEl: $reclamadoEl, ')
          ..write('citaReclamoId: $citaReclamoId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    clienteId,
    promocionId,
    ganadoEl,
    citaGanadaId,
    cicloDesdeAnterior,
    reclamadoEl,
    citaReclamoId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Premio &&
          other.id == this.id &&
          other.clienteId == this.clienteId &&
          other.promocionId == this.promocionId &&
          other.ganadoEl == this.ganadoEl &&
          other.citaGanadaId == this.citaGanadaId &&
          other.cicloDesdeAnterior == this.cicloDesdeAnterior &&
          other.reclamadoEl == this.reclamadoEl &&
          other.citaReclamoId == this.citaReclamoId);
}

class PremiosCompanion extends UpdateCompanion<Premio> {
  final Value<int> id;
  final Value<int> clienteId;
  final Value<int> promocionId;
  final Value<DateTime> ganadoEl;
  final Value<int?> citaGanadaId;
  final Value<DateTime?> cicloDesdeAnterior;
  final Value<DateTime?> reclamadoEl;
  final Value<int?> citaReclamoId;
  const PremiosCompanion({
    this.id = const Value.absent(),
    this.clienteId = const Value.absent(),
    this.promocionId = const Value.absent(),
    this.ganadoEl = const Value.absent(),
    this.citaGanadaId = const Value.absent(),
    this.cicloDesdeAnterior = const Value.absent(),
    this.reclamadoEl = const Value.absent(),
    this.citaReclamoId = const Value.absent(),
  });
  PremiosCompanion.insert({
    this.id = const Value.absent(),
    required int clienteId,
    required int promocionId,
    required DateTime ganadoEl,
    this.citaGanadaId = const Value.absent(),
    this.cicloDesdeAnterior = const Value.absent(),
    this.reclamadoEl = const Value.absent(),
    this.citaReclamoId = const Value.absent(),
  }) : clienteId = Value(clienteId),
       promocionId = Value(promocionId),
       ganadoEl = Value(ganadoEl);
  static Insertable<Premio> custom({
    Expression<int>? id,
    Expression<int>? clienteId,
    Expression<int>? promocionId,
    Expression<DateTime>? ganadoEl,
    Expression<int>? citaGanadaId,
    Expression<DateTime>? cicloDesdeAnterior,
    Expression<DateTime>? reclamadoEl,
    Expression<int>? citaReclamoId,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (clienteId != null) 'cliente_id': clienteId,
      if (promocionId != null) 'promocion_id': promocionId,
      if (ganadoEl != null) 'ganado_el': ganadoEl,
      if (citaGanadaId != null) 'cita_ganada_id': citaGanadaId,
      if (cicloDesdeAnterior != null)
        'ciclo_desde_anterior': cicloDesdeAnterior,
      if (reclamadoEl != null) 'reclamado_el': reclamadoEl,
      if (citaReclamoId != null) 'cita_reclamo_id': citaReclamoId,
    });
  }

  PremiosCompanion copyWith({
    Value<int>? id,
    Value<int>? clienteId,
    Value<int>? promocionId,
    Value<DateTime>? ganadoEl,
    Value<int?>? citaGanadaId,
    Value<DateTime?>? cicloDesdeAnterior,
    Value<DateTime?>? reclamadoEl,
    Value<int?>? citaReclamoId,
  }) {
    return PremiosCompanion(
      id: id ?? this.id,
      clienteId: clienteId ?? this.clienteId,
      promocionId: promocionId ?? this.promocionId,
      ganadoEl: ganadoEl ?? this.ganadoEl,
      citaGanadaId: citaGanadaId ?? this.citaGanadaId,
      cicloDesdeAnterior: cicloDesdeAnterior ?? this.cicloDesdeAnterior,
      reclamadoEl: reclamadoEl ?? this.reclamadoEl,
      citaReclamoId: citaReclamoId ?? this.citaReclamoId,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (clienteId.present) {
      map['cliente_id'] = Variable<int>(clienteId.value);
    }
    if (promocionId.present) {
      map['promocion_id'] = Variable<int>(promocionId.value);
    }
    if (ganadoEl.present) {
      map['ganado_el'] = Variable<DateTime>(ganadoEl.value);
    }
    if (citaGanadaId.present) {
      map['cita_ganada_id'] = Variable<int>(citaGanadaId.value);
    }
    if (cicloDesdeAnterior.present) {
      map['ciclo_desde_anterior'] = Variable<DateTime>(
        cicloDesdeAnterior.value,
      );
    }
    if (reclamadoEl.present) {
      map['reclamado_el'] = Variable<DateTime>(reclamadoEl.value);
    }
    if (citaReclamoId.present) {
      map['cita_reclamo_id'] = Variable<int>(citaReclamoId.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PremiosCompanion(')
          ..write('id: $id, ')
          ..write('clienteId: $clienteId, ')
          ..write('promocionId: $promocionId, ')
          ..write('ganadoEl: $ganadoEl, ')
          ..write('citaGanadaId: $citaGanadaId, ')
          ..write('cicloDesdeAnterior: $cicloDesdeAnterior, ')
          ..write('reclamadoEl: $reclamadoEl, ')
          ..write('citaReclamoId: $citaReclamoId')
          ..write(')'))
        .toString();
  }
}

class $AjustesTable extends Ajustes with TableInfo<$AjustesTable, Ajuste> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AjustesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _claveMeta = const VerificationMeta('clave');
  @override
  late final GeneratedColumn<String> clave = GeneratedColumn<String>(
    'clave',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valorMeta = const VerificationMeta('valor');
  @override
  late final GeneratedColumn<String> valor = GeneratedColumn<String>(
    'valor',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [clave, valor];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ajustes';
  @override
  VerificationContext validateIntegrity(
    Insertable<Ajuste> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('clave')) {
      context.handle(
        _claveMeta,
        clave.isAcceptableOrUnknown(data['clave']!, _claveMeta),
      );
    } else if (isInserting) {
      context.missing(_claveMeta);
    }
    if (data.containsKey('valor')) {
      context.handle(
        _valorMeta,
        valor.isAcceptableOrUnknown(data['valor']!, _valorMeta),
      );
    } else if (isInserting) {
      context.missing(_valorMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {clave};
  @override
  Ajuste map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Ajuste(
      clave: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}clave'],
      )!,
      valor: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}valor'],
      )!,
    );
  }

  @override
  $AjustesTable createAlias(String alias) {
    return $AjustesTable(attachedDatabase, alias);
  }
}

class Ajuste extends DataClass implements Insertable<Ajuste> {
  final String clave;
  final String valor;
  const Ajuste({required this.clave, required this.valor});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['clave'] = Variable<String>(clave);
    map['valor'] = Variable<String>(valor);
    return map;
  }

  AjustesCompanion toCompanion(bool nullToAbsent) {
    return AjustesCompanion(clave: Value(clave), valor: Value(valor));
  }

  factory Ajuste.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Ajuste(
      clave: serializer.fromJson<String>(json['clave']),
      valor: serializer.fromJson<String>(json['valor']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'clave': serializer.toJson<String>(clave),
      'valor': serializer.toJson<String>(valor),
    };
  }

  Ajuste copyWith({String? clave, String? valor}) =>
      Ajuste(clave: clave ?? this.clave, valor: valor ?? this.valor);
  Ajuste copyWithCompanion(AjustesCompanion data) {
    return Ajuste(
      clave: data.clave.present ? data.clave.value : this.clave,
      valor: data.valor.present ? data.valor.value : this.valor,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Ajuste(')
          ..write('clave: $clave, ')
          ..write('valor: $valor')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(clave, valor);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Ajuste &&
          other.clave == this.clave &&
          other.valor == this.valor);
}

class AjustesCompanion extends UpdateCompanion<Ajuste> {
  final Value<String> clave;
  final Value<String> valor;
  final Value<int> rowid;
  const AjustesCompanion({
    this.clave = const Value.absent(),
    this.valor = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AjustesCompanion.insert({
    required String clave,
    required String valor,
    this.rowid = const Value.absent(),
  }) : clave = Value(clave),
       valor = Value(valor);
  static Insertable<Ajuste> custom({
    Expression<String>? clave,
    Expression<String>? valor,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (clave != null) 'clave': clave,
      if (valor != null) 'valor': valor,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AjustesCompanion copyWith({
    Value<String>? clave,
    Value<String>? valor,
    Value<int>? rowid,
  }) {
    return AjustesCompanion(
      clave: clave ?? this.clave,
      valor: valor ?? this.valor,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (clave.present) {
      map['clave'] = Variable<String>(clave.value);
    }
    if (valor.present) {
      map['valor'] = Variable<String>(valor.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AjustesCompanion(')
          ..write('clave: $clave, ')
          ..write('valor: $valor, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$BaseDeDatos extends GeneratedDatabase {
  _$BaseDeDatos(QueryExecutor e) : super(e);
  $BaseDeDatosManager get managers => $BaseDeDatosManager(this);
  late final $PromocionesTable promociones = $PromocionesTable(this);
  late final $ClientesTable clientes = $ClientesTable(this);
  late final $ServiciosTable servicios = $ServiciosTable(this);
  late final $CitasTable citas = $CitasTable(this);
  late final $CitaServiciosTable citaServicios = $CitaServiciosTable(this);
  late final $CitaAdjuntosTable citaAdjuntos = $CitaAdjuntosTable(this);
  late final $HorariosBaseTable horariosBase = $HorariosBaseTable(this);
  late final $BloqueosTable bloqueos = $BloqueosTable(this);
  late final $PremiosTable premios = $PremiosTable(this);
  late final $AjustesTable ajustes = $AjustesTable(this);
  late final Index citaServiciosCita = Index(
    'cita_servicios_cita',
    'CREATE INDEX cita_servicios_cita ON cita_servicios (cita_id)',
  );
  late final Index citaAdjuntosCita = Index(
    'cita_adjuntos_cita',
    'CREATE INDEX cita_adjuntos_cita ON cita_adjuntos (cita_id)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    promociones,
    clientes,
    servicios,
    citas,
    citaServicios,
    citaAdjuntos,
    horariosBase,
    bloqueos,
    premios,
    ajustes,
    citaServiciosCita,
    citaAdjuntosCita,
  ];
}

typedef $$PromocionesTableCreateCompanionBuilder =
    PromocionesCompanion Function({
      Value<int> id,
      required String nombre,
      required int visitasNecesarias,
      required TipoPremio tipoPremio,
      Value<int?> descuentoPorcentaje,
      Value<bool> activa,
      Value<DateTime> creadaEn,
    });
typedef $$PromocionesTableUpdateCompanionBuilder =
    PromocionesCompanion Function({
      Value<int> id,
      Value<String> nombre,
      Value<int> visitasNecesarias,
      Value<TipoPremio> tipoPremio,
      Value<int?> descuentoPorcentaje,
      Value<bool> activa,
      Value<DateTime> creadaEn,
    });

final class $$PromocionesTableReferences
    extends BaseReferences<_$BaseDeDatos, $PromocionesTable, Promocion> {
  $$PromocionesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$ClientesTable, List<Cliente>> _clientesRefsTable(
    _$BaseDeDatos db,
  ) => MultiTypedResultKey.fromTable(
    db.clientes,
    aliasName: 'promociones__id__clientes__promocion_id',
  );

  $$ClientesTableProcessedTableManager get clientesRefs {
    final manager = $$ClientesTableTableManager(
      $_db,
      $_db.clientes,
    ).filter((f) => f.promocionId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_clientesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$PremiosTable, List<Premio>> _premiosRefsTable(
    _$BaseDeDatos db,
  ) => MultiTypedResultKey.fromTable(
    db.premios,
    aliasName: 'promociones__id__premios__promocion_id',
  );

  $$PremiosTableProcessedTableManager get premiosRefs {
    final manager = $$PremiosTableTableManager(
      $_db,
      $_db.premios,
    ).filter((f) => f.promocionId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_premiosRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$PromocionesTableFilterComposer
    extends Composer<_$BaseDeDatos, $PromocionesTable> {
  $$PromocionesTableFilterComposer({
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

  ColumnFilters<String> get nombre => $composableBuilder(
    column: $table.nombre,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get visitasNecesarias => $composableBuilder(
    column: $table.visitasNecesarias,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<TipoPremio, TipoPremio, String>
  get tipoPremio => $composableBuilder(
    column: $table.tipoPremio,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<int> get descuentoPorcentaje => $composableBuilder(
    column: $table.descuentoPorcentaje,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get activa => $composableBuilder(
    column: $table.activa,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get creadaEn => $composableBuilder(
    column: $table.creadaEn,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> clientesRefs(
    Expression<bool> Function($$ClientesTableFilterComposer f) f,
  ) {
    final $$ClientesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.clientes,
      getReferencedColumn: (t) => t.promocionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ClientesTableFilterComposer(
            $db: $db,
            $table: $db.clientes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> premiosRefs(
    Expression<bool> Function($$PremiosTableFilterComposer f) f,
  ) {
    final $$PremiosTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.premios,
      getReferencedColumn: (t) => t.promocionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PremiosTableFilterComposer(
            $db: $db,
            $table: $db.premios,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$PromocionesTableOrderingComposer
    extends Composer<_$BaseDeDatos, $PromocionesTable> {
  $$PromocionesTableOrderingComposer({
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

  ColumnOrderings<String> get nombre => $composableBuilder(
    column: $table.nombre,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get visitasNecesarias => $composableBuilder(
    column: $table.visitasNecesarias,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tipoPremio => $composableBuilder(
    column: $table.tipoPremio,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get descuentoPorcentaje => $composableBuilder(
    column: $table.descuentoPorcentaje,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get activa => $composableBuilder(
    column: $table.activa,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get creadaEn => $composableBuilder(
    column: $table.creadaEn,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PromocionesTableAnnotationComposer
    extends Composer<_$BaseDeDatos, $PromocionesTable> {
  $$PromocionesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get nombre =>
      $composableBuilder(column: $table.nombre, builder: (column) => column);

  GeneratedColumn<int> get visitasNecesarias => $composableBuilder(
    column: $table.visitasNecesarias,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<TipoPremio, String> get tipoPremio =>
      $composableBuilder(
        column: $table.tipoPremio,
        builder: (column) => column,
      );

  GeneratedColumn<int> get descuentoPorcentaje => $composableBuilder(
    column: $table.descuentoPorcentaje,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get activa =>
      $composableBuilder(column: $table.activa, builder: (column) => column);

  GeneratedColumn<DateTime> get creadaEn =>
      $composableBuilder(column: $table.creadaEn, builder: (column) => column);

  Expression<T> clientesRefs<T extends Object>(
    Expression<T> Function($$ClientesTableAnnotationComposer a) f,
  ) {
    final $$ClientesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.clientes,
      getReferencedColumn: (t) => t.promocionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ClientesTableAnnotationComposer(
            $db: $db,
            $table: $db.clientes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> premiosRefs<T extends Object>(
    Expression<T> Function($$PremiosTableAnnotationComposer a) f,
  ) {
    final $$PremiosTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.premios,
      getReferencedColumn: (t) => t.promocionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PremiosTableAnnotationComposer(
            $db: $db,
            $table: $db.premios,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$PromocionesTableTableManager
    extends
        RootTableManager<
          _$BaseDeDatos,
          $PromocionesTable,
          Promocion,
          $$PromocionesTableFilterComposer,
          $$PromocionesTableOrderingComposer,
          $$PromocionesTableAnnotationComposer,
          $$PromocionesTableCreateCompanionBuilder,
          $$PromocionesTableUpdateCompanionBuilder,
          (Promocion, $$PromocionesTableReferences),
          Promocion,
          PrefetchHooks Function({bool clientesRefs, bool premiosRefs})
        > {
  $$PromocionesTableTableManager(_$BaseDeDatos db, $PromocionesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PromocionesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PromocionesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PromocionesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> nombre = const Value.absent(),
                Value<int> visitasNecesarias = const Value.absent(),
                Value<TipoPremio> tipoPremio = const Value.absent(),
                Value<int?> descuentoPorcentaje = const Value.absent(),
                Value<bool> activa = const Value.absent(),
                Value<DateTime> creadaEn = const Value.absent(),
              }) => PromocionesCompanion(
                id: id,
                nombre: nombre,
                visitasNecesarias: visitasNecesarias,
                tipoPremio: tipoPremio,
                descuentoPorcentaje: descuentoPorcentaje,
                activa: activa,
                creadaEn: creadaEn,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String nombre,
                required int visitasNecesarias,
                required TipoPremio tipoPremio,
                Value<int?> descuentoPorcentaje = const Value.absent(),
                Value<bool> activa = const Value.absent(),
                Value<DateTime> creadaEn = const Value.absent(),
              }) => PromocionesCompanion.insert(
                id: id,
                nombre: nombre,
                visitasNecesarias: visitasNecesarias,
                tipoPremio: tipoPremio,
                descuentoPorcentaje: descuentoPorcentaje,
                activa: activa,
                creadaEn: creadaEn,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PromocionesTable, Promocion>(table),
                  $$PromocionesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({clientesRefs = false, premiosRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (clientesRefs) db.clientes,
                if (premiosRefs) db.premios,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (clientesRefs)
                    await $_getPrefetchedDataByColumns<
                      Promocion,
                      $PromocionesTable,
                      Cliente,
                      $ClientesTable
                    >(
                      currentTable: table,
                      referencedTable: $$PromocionesTableReferences
                          ._clientesRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$PromocionesTableReferences(
                            db,
                            table,
                            p0,
                          ).clientesRefs,
                      currentColumn: 'id',
                      referencedColumn: 'promocion_id',
                      typedResults: items,
                    ),
                  if (premiosRefs)
                    await $_getPrefetchedDataByColumns<
                      Promocion,
                      $PromocionesTable,
                      Premio,
                      $PremiosTable
                    >(
                      currentTable: table,
                      referencedTable: $$PromocionesTableReferences
                          ._premiosRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$PromocionesTableReferences(
                            db,
                            table,
                            p0,
                          ).premiosRefs,
                      currentColumn: 'id',
                      referencedColumn: 'promocion_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$PromocionesTableProcessedTableManager =
    ProcessedTableManager<
      _$BaseDeDatos,
      $PromocionesTable,
      Promocion,
      $$PromocionesTableFilterComposer,
      $$PromocionesTableOrderingComposer,
      $$PromocionesTableAnnotationComposer,
      $$PromocionesTableCreateCompanionBuilder,
      $$PromocionesTableUpdateCompanionBuilder,
      (Promocion, $$PromocionesTableReferences),
      Promocion,
      PrefetchHooks Function({bool clientesRefs, bool premiosRefs})
    >;
typedef $$ClientesTableCreateCompanionBuilder = ClientesCompanion Function({
  Value<int> id,
  required String nombre,
  Value<String?> telefono,
  Value<DateTime?> cumpleanos,
  Value<String?> notas,
  Value<DateTime?> fidelidadDesde,
  Value<int?> promocionId,
  Value<DateTime> creadaEn,
});
typedef $$ClientesTableUpdateCompanionBuilder = ClientesCompanion Function({
  Value<int> id,
  Value<String> nombre,
  Value<String?> telefono,
  Value<DateTime?> cumpleanos,
  Value<String?> notas,
  Value<DateTime?> fidelidadDesde,
  Value<int?> promocionId,
  Value<DateTime> creadaEn,
});

final class $$ClientesTableReferences
    extends BaseReferences<_$BaseDeDatos, $ClientesTable, Cliente> {
  $$ClientesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $PromocionesTable _promocionIdTable(_$BaseDeDatos db) =>
      db.promociones.createAlias('clientes__promocion_id__promociones__id');

  $$PromocionesTableProcessedTableManager? get promocionId {
    final $_column = $_itemColumn<int>('promocion_id');
    if ($_column == null) return null;
    final manager = $$PromocionesTableTableManager(
      $_db,
      $_db.promociones,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_promocionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$CitasTable, List<Cita>> _citasRefsTable(
    _$BaseDeDatos db,
  ) => MultiTypedResultKey.fromTable(
    db.citas,
    aliasName: 'clientes__id__citas__cliente_id',
  );

  $$CitasTableProcessedTableManager get citasRefs {
    final manager = $$CitasTableTableManager(
      $_db,
      $_db.citas,
    ).filter((f) => f.clienteId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_citasRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$PremiosTable, List<Premio>> _premiosRefsTable(
    _$BaseDeDatos db,
  ) => MultiTypedResultKey.fromTable(
    db.premios,
    aliasName: 'clientes__id__premios__cliente_id',
  );

  $$PremiosTableProcessedTableManager get premiosRefs {
    final manager = $$PremiosTableTableManager(
      $_db,
      $_db.premios,
    ).filter((f) => f.clienteId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_premiosRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ClientesTableFilterComposer
    extends Composer<_$BaseDeDatos, $ClientesTable> {
  $$ClientesTableFilterComposer({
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

  ColumnFilters<String> get nombre => $composableBuilder(
    column: $table.nombre,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get telefono => $composableBuilder(
    column: $table.telefono,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get cumpleanos => $composableBuilder(
    column: $table.cumpleanos,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notas => $composableBuilder(
    column: $table.notas,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get fidelidadDesde => $composableBuilder(
    column: $table.fidelidadDesde,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get creadaEn => $composableBuilder(
    column: $table.creadaEn,
    builder: (column) => ColumnFilters(column),
  );

  $$PromocionesTableFilterComposer get promocionId {
    final $$PromocionesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.promocionId,
      referencedTable: $db.promociones,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PromocionesTableFilterComposer(
            $db: $db,
            $table: $db.promociones,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> citasRefs(
    Expression<bool> Function($$CitasTableFilterComposer f) f,
  ) {
    final $$CitasTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.citas,
      getReferencedColumn: (t) => t.clienteId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CitasTableFilterComposer(
            $db: $db,
            $table: $db.citas,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> premiosRefs(
    Expression<bool> Function($$PremiosTableFilterComposer f) f,
  ) {
    final $$PremiosTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.premios,
      getReferencedColumn: (t) => t.clienteId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PremiosTableFilterComposer(
            $db: $db,
            $table: $db.premios,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ClientesTableOrderingComposer
    extends Composer<_$BaseDeDatos, $ClientesTable> {
  $$ClientesTableOrderingComposer({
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

  ColumnOrderings<String> get nombre => $composableBuilder(
    column: $table.nombre,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get telefono => $composableBuilder(
    column: $table.telefono,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get cumpleanos => $composableBuilder(
    column: $table.cumpleanos,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notas => $composableBuilder(
    column: $table.notas,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get fidelidadDesde => $composableBuilder(
    column: $table.fidelidadDesde,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get creadaEn => $composableBuilder(
    column: $table.creadaEn,
    builder: (column) => ColumnOrderings(column),
  );

  $$PromocionesTableOrderingComposer get promocionId {
    final $$PromocionesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.promocionId,
      referencedTable: $db.promociones,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PromocionesTableOrderingComposer(
            $db: $db,
            $table: $db.promociones,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ClientesTableAnnotationComposer
    extends Composer<_$BaseDeDatos, $ClientesTable> {
  $$ClientesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get nombre =>
      $composableBuilder(column: $table.nombre, builder: (column) => column);

  GeneratedColumn<String> get telefono =>
      $composableBuilder(column: $table.telefono, builder: (column) => column);

  GeneratedColumn<DateTime> get cumpleanos => $composableBuilder(
    column: $table.cumpleanos,
    builder: (column) => column,
  );

  GeneratedColumn<String> get notas =>
      $composableBuilder(column: $table.notas, builder: (column) => column);

  GeneratedColumn<DateTime> get fidelidadDesde => $composableBuilder(
    column: $table.fidelidadDesde,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get creadaEn =>
      $composableBuilder(column: $table.creadaEn, builder: (column) => column);

  $$PromocionesTableAnnotationComposer get promocionId {
    final $$PromocionesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.promocionId,
      referencedTable: $db.promociones,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PromocionesTableAnnotationComposer(
            $db: $db,
            $table: $db.promociones,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> citasRefs<T extends Object>(
    Expression<T> Function($$CitasTableAnnotationComposer a) f,
  ) {
    final $$CitasTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.citas,
      getReferencedColumn: (t) => t.clienteId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CitasTableAnnotationComposer(
            $db: $db,
            $table: $db.citas,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> premiosRefs<T extends Object>(
    Expression<T> Function($$PremiosTableAnnotationComposer a) f,
  ) {
    final $$PremiosTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.premios,
      getReferencedColumn: (t) => t.clienteId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PremiosTableAnnotationComposer(
            $db: $db,
            $table: $db.premios,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ClientesTableTableManager
    extends
        RootTableManager<
          _$BaseDeDatos,
          $ClientesTable,
          Cliente,
          $$ClientesTableFilterComposer,
          $$ClientesTableOrderingComposer,
          $$ClientesTableAnnotationComposer,
          $$ClientesTableCreateCompanionBuilder,
          $$ClientesTableUpdateCompanionBuilder,
          (Cliente, $$ClientesTableReferences),
          Cliente,
          PrefetchHooks Function({
            bool promocionId,
            bool citasRefs,
            bool premiosRefs,
          })
        > {
  $$ClientesTableTableManager(_$BaseDeDatos db, $ClientesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ClientesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ClientesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ClientesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> nombre = const Value.absent(),
                Value<String?> telefono = const Value.absent(),
                Value<DateTime?> cumpleanos = const Value.absent(),
                Value<String?> notas = const Value.absent(),
                Value<DateTime?> fidelidadDesde = const Value.absent(),
                Value<int?> promocionId = const Value.absent(),
                Value<DateTime> creadaEn = const Value.absent(),
              }) => ClientesCompanion(
                id: id,
                nombre: nombre,
                telefono: telefono,
                cumpleanos: cumpleanos,
                notas: notas,
                fidelidadDesde: fidelidadDesde,
                promocionId: promocionId,
                creadaEn: creadaEn,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String nombre,
                Value<String?> telefono = const Value.absent(),
                Value<DateTime?> cumpleanos = const Value.absent(),
                Value<String?> notas = const Value.absent(),
                Value<DateTime?> fidelidadDesde = const Value.absent(),
                Value<int?> promocionId = const Value.absent(),
                Value<DateTime> creadaEn = const Value.absent(),
              }) => ClientesCompanion.insert(
                id: id,
                nombre: nombre,
                telefono: telefono,
                cumpleanos: cumpleanos,
                notas: notas,
                fidelidadDesde: fidelidadDesde,
                promocionId: promocionId,
                creadaEn: creadaEn,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ClientesTable, Cliente>(table),
                  $$ClientesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({promocionId = false, citasRefs = false, premiosRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (citasRefs) db.citas,
                    if (premiosRefs) db.premios,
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
                        if (promocionId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.promocionId,
                            referencedTable: $$ClientesTableReferences
                                ._promocionIdTable(db),
                            referencedColumn: $$ClientesTableReferences
                                ._promocionIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (citasRefs)
                        await $_getPrefetchedDataByColumns<
                          Cliente,
                          $ClientesTable,
                          Cita,
                          $CitasTable
                        >(
                          currentTable: table,
                          referencedTable: $$ClientesTableReferences
                              ._citasRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ClientesTableReferences(
                                db,
                                table,
                                p0,
                              ).citasRefs,
                          currentColumn: 'id',
                          referencedColumn: 'cliente_id',
                          typedResults: items,
                        ),
                      if (premiosRefs)
                        await $_getPrefetchedDataByColumns<
                          Cliente,
                          $ClientesTable,
                          Premio,
                          $PremiosTable
                        >(
                          currentTable: table,
                          referencedTable: $$ClientesTableReferences
                              ._premiosRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ClientesTableReferences(
                                db,
                                table,
                                p0,
                              ).premiosRefs,
                          currentColumn: 'id',
                          referencedColumn: 'cliente_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$ClientesTableProcessedTableManager =
    ProcessedTableManager<
      _$BaseDeDatos,
      $ClientesTable,
      Cliente,
      $$ClientesTableFilterComposer,
      $$ClientesTableOrderingComposer,
      $$ClientesTableAnnotationComposer,
      $$ClientesTableCreateCompanionBuilder,
      $$ClientesTableUpdateCompanionBuilder,
      (Cliente, $$ClientesTableReferences),
      Cliente,
      PrefetchHooks Function({
        bool promocionId,
        bool citasRefs,
        bool premiosRefs,
      })
    >;
typedef $$ServiciosTableCreateCompanionBuilder = ServiciosCompanion Function({
  Value<int> id,
  required String nombre,
  required int duracionMinutos,
  Value<double?> precio,
  Value<bool> activo,
});
typedef $$ServiciosTableUpdateCompanionBuilder = ServiciosCompanion Function({
  Value<int> id,
  Value<String> nombre,
  Value<int> duracionMinutos,
  Value<double?> precio,
  Value<bool> activo,
});

final class $$ServiciosTableReferences
    extends BaseReferences<_$BaseDeDatos, $ServiciosTable, Servicio> {
  $$ServiciosTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$CitaServiciosTable, List<CitaServicio>>
  _citaServiciosRefsTable(_$BaseDeDatos db) => MultiTypedResultKey.fromTable(
    db.citaServicios,
    aliasName: 'servicios__id__cita_servicios__servicio_id',
  );

  $$CitaServiciosTableProcessedTableManager get citaServiciosRefs {
    final manager = $$CitaServiciosTableTableManager(
      $_db,
      $_db.citaServicios,
    ).filter((f) => f.servicioId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_citaServiciosRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ServiciosTableFilterComposer
    extends Composer<_$BaseDeDatos, $ServiciosTable> {
  $$ServiciosTableFilterComposer({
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

  ColumnFilters<String> get nombre => $composableBuilder(
    column: $table.nombre,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get duracionMinutos => $composableBuilder(
    column: $table.duracionMinutos,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get precio => $composableBuilder(
    column: $table.precio,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get activo => $composableBuilder(
    column: $table.activo,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> citaServiciosRefs(
    Expression<bool> Function($$CitaServiciosTableFilterComposer f) f,
  ) {
    final $$CitaServiciosTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.citaServicios,
      getReferencedColumn: (t) => t.servicioId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CitaServiciosTableFilterComposer(
            $db: $db,
            $table: $db.citaServicios,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ServiciosTableOrderingComposer
    extends Composer<_$BaseDeDatos, $ServiciosTable> {
  $$ServiciosTableOrderingComposer({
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

  ColumnOrderings<String> get nombre => $composableBuilder(
    column: $table.nombre,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get duracionMinutos => $composableBuilder(
    column: $table.duracionMinutos,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get precio => $composableBuilder(
    column: $table.precio,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get activo => $composableBuilder(
    column: $table.activo,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ServiciosTableAnnotationComposer
    extends Composer<_$BaseDeDatos, $ServiciosTable> {
  $$ServiciosTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get nombre =>
      $composableBuilder(column: $table.nombre, builder: (column) => column);

  GeneratedColumn<int> get duracionMinutos => $composableBuilder(
    column: $table.duracionMinutos,
    builder: (column) => column,
  );

  GeneratedColumn<double> get precio =>
      $composableBuilder(column: $table.precio, builder: (column) => column);

  GeneratedColumn<bool> get activo =>
      $composableBuilder(column: $table.activo, builder: (column) => column);

  Expression<T> citaServiciosRefs<T extends Object>(
    Expression<T> Function($$CitaServiciosTableAnnotationComposer a) f,
  ) {
    final $$CitaServiciosTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.citaServicios,
      getReferencedColumn: (t) => t.servicioId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CitaServiciosTableAnnotationComposer(
            $db: $db,
            $table: $db.citaServicios,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ServiciosTableTableManager
    extends
        RootTableManager<
          _$BaseDeDatos,
          $ServiciosTable,
          Servicio,
          $$ServiciosTableFilterComposer,
          $$ServiciosTableOrderingComposer,
          $$ServiciosTableAnnotationComposer,
          $$ServiciosTableCreateCompanionBuilder,
          $$ServiciosTableUpdateCompanionBuilder,
          (Servicio, $$ServiciosTableReferences),
          Servicio,
          PrefetchHooks Function({bool citaServiciosRefs})
        > {
  $$ServiciosTableTableManager(_$BaseDeDatos db, $ServiciosTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ServiciosTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ServiciosTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ServiciosTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> nombre = const Value.absent(),
                Value<int> duracionMinutos = const Value.absent(),
                Value<double?> precio = const Value.absent(),
                Value<bool> activo = const Value.absent(),
              }) => ServiciosCompanion(
                id: id,
                nombre: nombre,
                duracionMinutos: duracionMinutos,
                precio: precio,
                activo: activo,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String nombre,
                required int duracionMinutos,
                Value<double?> precio = const Value.absent(),
                Value<bool> activo = const Value.absent(),
              }) => ServiciosCompanion.insert(
                id: id,
                nombre: nombre,
                duracionMinutos: duracionMinutos,
                precio: precio,
                activo: activo,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ServiciosTable, Servicio>(table),
                  $$ServiciosTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({citaServiciosRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (citaServiciosRefs) db.citaServicios,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (citaServiciosRefs)
                    await $_getPrefetchedDataByColumns<
                      Servicio,
                      $ServiciosTable,
                      CitaServicio,
                      $CitaServiciosTable
                    >(
                      currentTable: table,
                      referencedTable: $$ServiciosTableReferences
                          ._citaServiciosRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$ServiciosTableReferences(
                            db,
                            table,
                            p0,
                          ).citaServiciosRefs,
                      currentColumn: 'id',
                      referencedColumn: 'servicio_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$ServiciosTableProcessedTableManager =
    ProcessedTableManager<
      _$BaseDeDatos,
      $ServiciosTable,
      Servicio,
      $$ServiciosTableFilterComposer,
      $$ServiciosTableOrderingComposer,
      $$ServiciosTableAnnotationComposer,
      $$ServiciosTableCreateCompanionBuilder,
      $$ServiciosTableUpdateCompanionBuilder,
      (Servicio, $$ServiciosTableReferences),
      Servicio,
      PrefetchHooks Function({bool citaServiciosRefs})
    >;
typedef $$CitasTableCreateCompanionBuilder = CitasCompanion Function({
  Value<int> id,
  Value<int?> clienteId,
  required DateTime inicio,
  required DateTime fin,
  Value<EstadoCita> estado,
  Value<String?> notas,
  Value<String?> invitadoNombre,
});
typedef $$CitasTableUpdateCompanionBuilder = CitasCompanion Function({
  Value<int> id,
  Value<int?> clienteId,
  Value<DateTime> inicio,
  Value<DateTime> fin,
  Value<EstadoCita> estado,
  Value<String?> notas,
  Value<String?> invitadoNombre,
});

final class $$CitasTableReferences
    extends BaseReferences<_$BaseDeDatos, $CitasTable, Cita> {
  $$CitasTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ClientesTable _clienteIdTable(_$BaseDeDatos db) =>
      db.clientes.createAlias('citas__cliente_id__clientes__id');

  $$ClientesTableProcessedTableManager? get clienteId {
    final $_column = $_itemColumn<int>('cliente_id');
    if ($_column == null) return null;
    final manager = $$ClientesTableTableManager(
      $_db,
      $_db.clientes,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_clienteIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$CitaServiciosTable, List<CitaServicio>>
  _citaServiciosRefsTable(_$BaseDeDatos db) => MultiTypedResultKey.fromTable(
    db.citaServicios,
    aliasName: 'citas__id__cita_servicios__cita_id',
  );

  $$CitaServiciosTableProcessedTableManager get citaServiciosRefs {
    final manager = $$CitaServiciosTableTableManager(
      $_db,
      $_db.citaServicios,
    ).filter((f) => f.citaId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_citaServiciosRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$CitaAdjuntosTable, List<CitaAdjunto>>
  _citaAdjuntosRefsTable(_$BaseDeDatos db) => MultiTypedResultKey.fromTable(
    db.citaAdjuntos,
    aliasName: 'citas__id__cita_adjuntos__cita_id',
  );

  $$CitaAdjuntosTableProcessedTableManager get citaAdjuntosRefs {
    final manager = $$CitaAdjuntosTableTableManager(
      $_db,
      $_db.citaAdjuntos,
    ).filter((f) => f.citaId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_citaAdjuntosRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$PremiosTable, List<Premio>> _premiosGanadosTable(
    _$BaseDeDatos db,
  ) => MultiTypedResultKey.fromTable(
    db.premios,
    aliasName: 'citas__id__premios__cita_ganada_id',
  );

  $$PremiosTableProcessedTableManager get premiosGanados {
    final manager = $$PremiosTableTableManager(
      $_db,
      $_db.premios,
    ).filter((f) => f.citaGanadaId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_premiosGanadosTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$PremiosTable, List<Premio>>
  _premiosReclamadosTable(_$BaseDeDatos db) => MultiTypedResultKey.fromTable(
    db.premios,
    aliasName: 'citas__id__premios__cita_reclamo_id',
  );

  $$PremiosTableProcessedTableManager get premiosReclamados {
    final manager = $$PremiosTableTableManager(
      $_db,
      $_db.premios,
    ).filter((f) => f.citaReclamoId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_premiosReclamadosTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$CitasTableFilterComposer extends Composer<_$BaseDeDatos, $CitasTable> {
  $$CitasTableFilterComposer({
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

  ColumnFilters<DateTime> get inicio => $composableBuilder(
    column: $table.inicio,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get fin => $composableBuilder(
    column: $table.fin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<EstadoCita, EstadoCita, String> get estado =>
      $composableBuilder(
        column: $table.estado,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<String> get notas => $composableBuilder(
    column: $table.notas,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get invitadoNombre => $composableBuilder(
    column: $table.invitadoNombre,
    builder: (column) => ColumnFilters(column),
  );

  $$ClientesTableFilterComposer get clienteId {
    final $$ClientesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.clienteId,
      referencedTable: $db.clientes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ClientesTableFilterComposer(
            $db: $db,
            $table: $db.clientes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> citaServiciosRefs(
    Expression<bool> Function($$CitaServiciosTableFilterComposer f) f,
  ) {
    final $$CitaServiciosTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.citaServicios,
      getReferencedColumn: (t) => t.citaId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CitaServiciosTableFilterComposer(
            $db: $db,
            $table: $db.citaServicios,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> citaAdjuntosRefs(
    Expression<bool> Function($$CitaAdjuntosTableFilterComposer f) f,
  ) {
    final $$CitaAdjuntosTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.citaAdjuntos,
      getReferencedColumn: (t) => t.citaId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CitaAdjuntosTableFilterComposer(
            $db: $db,
            $table: $db.citaAdjuntos,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> premiosGanados(
    Expression<bool> Function($$PremiosTableFilterComposer f) f,
  ) {
    final $$PremiosTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.premios,
      getReferencedColumn: (t) => t.citaGanadaId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PremiosTableFilterComposer(
            $db: $db,
            $table: $db.premios,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> premiosReclamados(
    Expression<bool> Function($$PremiosTableFilterComposer f) f,
  ) {
    final $$PremiosTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.premios,
      getReferencedColumn: (t) => t.citaReclamoId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PremiosTableFilterComposer(
            $db: $db,
            $table: $db.premios,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CitasTableOrderingComposer
    extends Composer<_$BaseDeDatos, $CitasTable> {
  $$CitasTableOrderingComposer({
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

  ColumnOrderings<DateTime> get inicio => $composableBuilder(
    column: $table.inicio,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get fin => $composableBuilder(
    column: $table.fin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get estado => $composableBuilder(
    column: $table.estado,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notas => $composableBuilder(
    column: $table.notas,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get invitadoNombre => $composableBuilder(
    column: $table.invitadoNombre,
    builder: (column) => ColumnOrderings(column),
  );

  $$ClientesTableOrderingComposer get clienteId {
    final $$ClientesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.clienteId,
      referencedTable: $db.clientes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ClientesTableOrderingComposer(
            $db: $db,
            $table: $db.clientes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CitasTableAnnotationComposer
    extends Composer<_$BaseDeDatos, $CitasTable> {
  $$CitasTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get inicio =>
      $composableBuilder(column: $table.inicio, builder: (column) => column);

  GeneratedColumn<DateTime> get fin =>
      $composableBuilder(column: $table.fin, builder: (column) => column);

  GeneratedColumnWithTypeConverter<EstadoCita, String> get estado =>
      $composableBuilder(column: $table.estado, builder: (column) => column);

  GeneratedColumn<String> get notas =>
      $composableBuilder(column: $table.notas, builder: (column) => column);

  GeneratedColumn<String> get invitadoNombre => $composableBuilder(
    column: $table.invitadoNombre,
    builder: (column) => column,
  );

  $$ClientesTableAnnotationComposer get clienteId {
    final $$ClientesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.clienteId,
      referencedTable: $db.clientes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ClientesTableAnnotationComposer(
            $db: $db,
            $table: $db.clientes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> citaServiciosRefs<T extends Object>(
    Expression<T> Function($$CitaServiciosTableAnnotationComposer a) f,
  ) {
    final $$CitaServiciosTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.citaServicios,
      getReferencedColumn: (t) => t.citaId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CitaServiciosTableAnnotationComposer(
            $db: $db,
            $table: $db.citaServicios,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> citaAdjuntosRefs<T extends Object>(
    Expression<T> Function($$CitaAdjuntosTableAnnotationComposer a) f,
  ) {
    final $$CitaAdjuntosTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.citaAdjuntos,
      getReferencedColumn: (t) => t.citaId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CitaAdjuntosTableAnnotationComposer(
            $db: $db,
            $table: $db.citaAdjuntos,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> premiosGanados<T extends Object>(
    Expression<T> Function($$PremiosTableAnnotationComposer a) f,
  ) {
    final $$PremiosTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.premios,
      getReferencedColumn: (t) => t.citaGanadaId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PremiosTableAnnotationComposer(
            $db: $db,
            $table: $db.premios,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> premiosReclamados<T extends Object>(
    Expression<T> Function($$PremiosTableAnnotationComposer a) f,
  ) {
    final $$PremiosTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.premios,
      getReferencedColumn: (t) => t.citaReclamoId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PremiosTableAnnotationComposer(
            $db: $db,
            $table: $db.premios,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CitasTableTableManager
    extends
        RootTableManager<
          _$BaseDeDatos,
          $CitasTable,
          Cita,
          $$CitasTableFilterComposer,
          $$CitasTableOrderingComposer,
          $$CitasTableAnnotationComposer,
          $$CitasTableCreateCompanionBuilder,
          $$CitasTableUpdateCompanionBuilder,
          (Cita, $$CitasTableReferences),
          Cita,
          PrefetchHooks Function({
            bool clienteId,
            bool citaServiciosRefs,
            bool citaAdjuntosRefs,
            bool premiosGanados,
            bool premiosReclamados,
          })
        > {
  $$CitasTableTableManager(_$BaseDeDatos db, $CitasTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CitasTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CitasTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CitasTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int?> clienteId = const Value.absent(),
                Value<DateTime> inicio = const Value.absent(),
                Value<DateTime> fin = const Value.absent(),
                Value<EstadoCita> estado = const Value.absent(),
                Value<String?> notas = const Value.absent(),
                Value<String?> invitadoNombre = const Value.absent(),
              }) => CitasCompanion(
                id: id,
                clienteId: clienteId,
                inicio: inicio,
                fin: fin,
                estado: estado,
                notas: notas,
                invitadoNombre: invitadoNombre,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int?> clienteId = const Value.absent(),
                required DateTime inicio,
                required DateTime fin,
                Value<EstadoCita> estado = const Value.absent(),
                Value<String?> notas = const Value.absent(),
                Value<String?> invitadoNombre = const Value.absent(),
              }) => CitasCompanion.insert(
                id: id,
                clienteId: clienteId,
                inicio: inicio,
                fin: fin,
                estado: estado,
                notas: notas,
                invitadoNombre: invitadoNombre,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CitasTable, Cita>(table),
                  $$CitasTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                clienteId = false,
                citaServiciosRefs = false,
                citaAdjuntosRefs = false,
                premiosGanados = false,
                premiosReclamados = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (citaServiciosRefs) db.citaServicios,
                    if (citaAdjuntosRefs) db.citaAdjuntos,
                    if (premiosGanados) db.premios,
                    if (premiosReclamados) db.premios,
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
                        if (clienteId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.clienteId,
                            referencedTable: $$CitasTableReferences
                                ._clienteIdTable(db),
                            referencedColumn: $$CitasTableReferences
                                ._clienteIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (citaServiciosRefs)
                        await $_getPrefetchedDataByColumns<
                          Cita,
                          $CitasTable,
                          CitaServicio,
                          $CitaServiciosTable
                        >(
                          currentTable: table,
                          referencedTable: $$CitasTableReferences
                              ._citaServiciosRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$CitasTableReferences(
                                db,
                                table,
                                p0,
                              ).citaServiciosRefs,
                          currentColumn: 'id',
                          referencedColumn: 'cita_id',
                          typedResults: items,
                        ),
                      if (citaAdjuntosRefs)
                        await $_getPrefetchedDataByColumns<
                          Cita,
                          $CitasTable,
                          CitaAdjunto,
                          $CitaAdjuntosTable
                        >(
                          currentTable: table,
                          referencedTable: $$CitasTableReferences
                              ._citaAdjuntosRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$CitasTableReferences(
                                db,
                                table,
                                p0,
                              ).citaAdjuntosRefs,
                          currentColumn: 'id',
                          referencedColumn: 'cita_id',
                          typedResults: items,
                        ),
                      if (premiosGanados)
                        await $_getPrefetchedDataByColumns<
                          Cita,
                          $CitasTable,
                          Premio,
                          $PremiosTable
                        >(
                          currentTable: table,
                          referencedTable: $$CitasTableReferences
                              ._premiosGanadosTable(db),
                          managerFromTypedResult: (p0) =>
                              $$CitasTableReferences(
                                db,
                                table,
                                p0,
                              ).premiosGanados,
                          currentColumn: 'id',
                          referencedColumn: 'cita_ganada_id',
                          typedResults: items,
                        ),
                      if (premiosReclamados)
                        await $_getPrefetchedDataByColumns<
                          Cita,
                          $CitasTable,
                          Premio,
                          $PremiosTable
                        >(
                          currentTable: table,
                          referencedTable: $$CitasTableReferences
                              ._premiosReclamadosTable(db),
                          managerFromTypedResult: (p0) =>
                              $$CitasTableReferences(
                                db,
                                table,
                                p0,
                              ).premiosReclamados,
                          currentColumn: 'id',
                          referencedColumn: 'cita_reclamo_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$CitasTableProcessedTableManager =
    ProcessedTableManager<
      _$BaseDeDatos,
      $CitasTable,
      Cita,
      $$CitasTableFilterComposer,
      $$CitasTableOrderingComposer,
      $$CitasTableAnnotationComposer,
      $$CitasTableCreateCompanionBuilder,
      $$CitasTableUpdateCompanionBuilder,
      (Cita, $$CitasTableReferences),
      Cita,
      PrefetchHooks Function({
        bool clienteId,
        bool citaServiciosRefs,
        bool citaAdjuntosRefs,
        bool premiosGanados,
        bool premiosReclamados,
      })
    >;
typedef $$CitaServiciosTableCreateCompanionBuilder =
    CitaServiciosCompanion Function({
      Value<int> id,
      required int citaId,
      required int servicioId,
      required int orden,
      required int duracionMinutos,
      Value<double?> precio,
    });
typedef $$CitaServiciosTableUpdateCompanionBuilder =
    CitaServiciosCompanion Function({
      Value<int> id,
      Value<int> citaId,
      Value<int> servicioId,
      Value<int> orden,
      Value<int> duracionMinutos,
      Value<double?> precio,
    });

final class $$CitaServiciosTableReferences
    extends BaseReferences<_$BaseDeDatos, $CitaServiciosTable, CitaServicio> {
  $$CitaServiciosTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $CitasTable _citaIdTable(_$BaseDeDatos db) =>
      db.citas.createAlias('cita_servicios__cita_id__citas__id');

  $$CitasTableProcessedTableManager get citaId {
    final $_column = $_itemColumn<int>('cita_id')!;

    final manager = $$CitasTableTableManager(
      $_db,
      $_db.citas,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_citaIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $ServiciosTable _servicioIdTable(_$BaseDeDatos db) =>
      db.servicios.createAlias('cita_servicios__servicio_id__servicios__id');

  $$ServiciosTableProcessedTableManager get servicioId {
    final $_column = $_itemColumn<int>('servicio_id')!;

    final manager = $$ServiciosTableTableManager(
      $_db,
      $_db.servicios,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_servicioIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$CitaServiciosTableFilterComposer
    extends Composer<_$BaseDeDatos, $CitaServiciosTable> {
  $$CitaServiciosTableFilterComposer({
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

  ColumnFilters<int> get orden => $composableBuilder(
    column: $table.orden,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get duracionMinutos => $composableBuilder(
    column: $table.duracionMinutos,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get precio => $composableBuilder(
    column: $table.precio,
    builder: (column) => ColumnFilters(column),
  );

  $$CitasTableFilterComposer get citaId {
    final $$CitasTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.citaId,
      referencedTable: $db.citas,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CitasTableFilterComposer(
            $db: $db,
            $table: $db.citas,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ServiciosTableFilterComposer get servicioId {
    final $$ServiciosTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.servicioId,
      referencedTable: $db.servicios,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ServiciosTableFilterComposer(
            $db: $db,
            $table: $db.servicios,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CitaServiciosTableOrderingComposer
    extends Composer<_$BaseDeDatos, $CitaServiciosTable> {
  $$CitaServiciosTableOrderingComposer({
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

  ColumnOrderings<int> get orden => $composableBuilder(
    column: $table.orden,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get duracionMinutos => $composableBuilder(
    column: $table.duracionMinutos,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get precio => $composableBuilder(
    column: $table.precio,
    builder: (column) => ColumnOrderings(column),
  );

  $$CitasTableOrderingComposer get citaId {
    final $$CitasTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.citaId,
      referencedTable: $db.citas,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CitasTableOrderingComposer(
            $db: $db,
            $table: $db.citas,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ServiciosTableOrderingComposer get servicioId {
    final $$ServiciosTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.servicioId,
      referencedTable: $db.servicios,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ServiciosTableOrderingComposer(
            $db: $db,
            $table: $db.servicios,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CitaServiciosTableAnnotationComposer
    extends Composer<_$BaseDeDatos, $CitaServiciosTable> {
  $$CitaServiciosTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get orden =>
      $composableBuilder(column: $table.orden, builder: (column) => column);

  GeneratedColumn<int> get duracionMinutos => $composableBuilder(
    column: $table.duracionMinutos,
    builder: (column) => column,
  );

  GeneratedColumn<double> get precio =>
      $composableBuilder(column: $table.precio, builder: (column) => column);

  $$CitasTableAnnotationComposer get citaId {
    final $$CitasTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.citaId,
      referencedTable: $db.citas,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CitasTableAnnotationComposer(
            $db: $db,
            $table: $db.citas,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ServiciosTableAnnotationComposer get servicioId {
    final $$ServiciosTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.servicioId,
      referencedTable: $db.servicios,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ServiciosTableAnnotationComposer(
            $db: $db,
            $table: $db.servicios,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CitaServiciosTableTableManager
    extends
        RootTableManager<
          _$BaseDeDatos,
          $CitaServiciosTable,
          CitaServicio,
          $$CitaServiciosTableFilterComposer,
          $$CitaServiciosTableOrderingComposer,
          $$CitaServiciosTableAnnotationComposer,
          $$CitaServiciosTableCreateCompanionBuilder,
          $$CitaServiciosTableUpdateCompanionBuilder,
          (CitaServicio, $$CitaServiciosTableReferences),
          CitaServicio,
          PrefetchHooks Function({bool citaId, bool servicioId})
        > {
  $$CitaServiciosTableTableManager(_$BaseDeDatos db, $CitaServiciosTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CitaServiciosTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CitaServiciosTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CitaServiciosTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> citaId = const Value.absent(),
                Value<int> servicioId = const Value.absent(),
                Value<int> orden = const Value.absent(),
                Value<int> duracionMinutos = const Value.absent(),
                Value<double?> precio = const Value.absent(),
              }) => CitaServiciosCompanion(
                id: id,
                citaId: citaId,
                servicioId: servicioId,
                orden: orden,
                duracionMinutos: duracionMinutos,
                precio: precio,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int citaId,
                required int servicioId,
                required int orden,
                required int duracionMinutos,
                Value<double?> precio = const Value.absent(),
              }) => CitaServiciosCompanion.insert(
                id: id,
                citaId: citaId,
                servicioId: servicioId,
                orden: orden,
                duracionMinutos: duracionMinutos,
                precio: precio,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CitaServiciosTable, CitaServicio>(table),
                  $$CitaServiciosTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({citaId = false, servicioId = false}) {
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
                    if (citaId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.citaId,
                        referencedTable: $$CitaServiciosTableReferences
                            ._citaIdTable(db),
                        referencedColumn: $$CitaServiciosTableReferences
                            ._citaIdTable(db)
                            .id,
                      ) as T;
                    }
                    if (servicioId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.servicioId,
                        referencedTable: $$CitaServiciosTableReferences
                            ._servicioIdTable(db),
                        referencedColumn: $$CitaServiciosTableReferences
                            ._servicioIdTable(db)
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

typedef $$CitaServiciosTableProcessedTableManager =
    ProcessedTableManager<
      _$BaseDeDatos,
      $CitaServiciosTable,
      CitaServicio,
      $$CitaServiciosTableFilterComposer,
      $$CitaServiciosTableOrderingComposer,
      $$CitaServiciosTableAnnotationComposer,
      $$CitaServiciosTableCreateCompanionBuilder,
      $$CitaServiciosTableUpdateCompanionBuilder,
      (CitaServicio, $$CitaServiciosTableReferences),
      CitaServicio,
      PrefetchHooks Function({bool citaId, bool servicioId})
    >;
typedef $$CitaAdjuntosTableCreateCompanionBuilder =
    CitaAdjuntosCompanion Function({
      Value<int> id,
      required int citaId,
      required String archivo,
      required DateTime creadoEl,
    });
typedef $$CitaAdjuntosTableUpdateCompanionBuilder =
    CitaAdjuntosCompanion Function({
      Value<int> id,
      Value<int> citaId,
      Value<String> archivo,
      Value<DateTime> creadoEl,
    });

final class $$CitaAdjuntosTableReferences
    extends BaseReferences<_$BaseDeDatos, $CitaAdjuntosTable, CitaAdjunto> {
  $$CitaAdjuntosTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $CitasTable _citaIdTable(_$BaseDeDatos db) =>
      db.citas.createAlias('cita_adjuntos__cita_id__citas__id');

  $$CitasTableProcessedTableManager get citaId {
    final $_column = $_itemColumn<int>('cita_id')!;

    final manager = $$CitasTableTableManager(
      $_db,
      $_db.citas,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_citaIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$CitaAdjuntosTableFilterComposer
    extends Composer<_$BaseDeDatos, $CitaAdjuntosTable> {
  $$CitaAdjuntosTableFilterComposer({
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

  ColumnFilters<String> get archivo => $composableBuilder(
    column: $table.archivo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get creadoEl => $composableBuilder(
    column: $table.creadoEl,
    builder: (column) => ColumnFilters(column),
  );

  $$CitasTableFilterComposer get citaId {
    final $$CitasTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.citaId,
      referencedTable: $db.citas,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CitasTableFilterComposer(
            $db: $db,
            $table: $db.citas,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CitaAdjuntosTableOrderingComposer
    extends Composer<_$BaseDeDatos, $CitaAdjuntosTable> {
  $$CitaAdjuntosTableOrderingComposer({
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

  ColumnOrderings<String> get archivo => $composableBuilder(
    column: $table.archivo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get creadoEl => $composableBuilder(
    column: $table.creadoEl,
    builder: (column) => ColumnOrderings(column),
  );

  $$CitasTableOrderingComposer get citaId {
    final $$CitasTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.citaId,
      referencedTable: $db.citas,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CitasTableOrderingComposer(
            $db: $db,
            $table: $db.citas,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CitaAdjuntosTableAnnotationComposer
    extends Composer<_$BaseDeDatos, $CitaAdjuntosTable> {
  $$CitaAdjuntosTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get archivo =>
      $composableBuilder(column: $table.archivo, builder: (column) => column);

  GeneratedColumn<DateTime> get creadoEl =>
      $composableBuilder(column: $table.creadoEl, builder: (column) => column);

  $$CitasTableAnnotationComposer get citaId {
    final $$CitasTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.citaId,
      referencedTable: $db.citas,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CitasTableAnnotationComposer(
            $db: $db,
            $table: $db.citas,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CitaAdjuntosTableTableManager
    extends
        RootTableManager<
          _$BaseDeDatos,
          $CitaAdjuntosTable,
          CitaAdjunto,
          $$CitaAdjuntosTableFilterComposer,
          $$CitaAdjuntosTableOrderingComposer,
          $$CitaAdjuntosTableAnnotationComposer,
          $$CitaAdjuntosTableCreateCompanionBuilder,
          $$CitaAdjuntosTableUpdateCompanionBuilder,
          (CitaAdjunto, $$CitaAdjuntosTableReferences),
          CitaAdjunto,
          PrefetchHooks Function({bool citaId})
        > {
  $$CitaAdjuntosTableTableManager(_$BaseDeDatos db, $CitaAdjuntosTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CitaAdjuntosTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CitaAdjuntosTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CitaAdjuntosTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> citaId = const Value.absent(),
                Value<String> archivo = const Value.absent(),
                Value<DateTime> creadoEl = const Value.absent(),
              }) => CitaAdjuntosCompanion(
                id: id,
                citaId: citaId,
                archivo: archivo,
                creadoEl: creadoEl,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int citaId,
                required String archivo,
                required DateTime creadoEl,
              }) => CitaAdjuntosCompanion.insert(
                id: id,
                citaId: citaId,
                archivo: archivo,
                creadoEl: creadoEl,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CitaAdjuntosTable, CitaAdjunto>(table),
                  $$CitaAdjuntosTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({citaId = false}) {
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
                    if (citaId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.citaId,
                        referencedTable: $$CitaAdjuntosTableReferences
                            ._citaIdTable(db),
                        referencedColumn: $$CitaAdjuntosTableReferences
                            ._citaIdTable(db)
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

typedef $$CitaAdjuntosTableProcessedTableManager =
    ProcessedTableManager<
      _$BaseDeDatos,
      $CitaAdjuntosTable,
      CitaAdjunto,
      $$CitaAdjuntosTableFilterComposer,
      $$CitaAdjuntosTableOrderingComposer,
      $$CitaAdjuntosTableAnnotationComposer,
      $$CitaAdjuntosTableCreateCompanionBuilder,
      $$CitaAdjuntosTableUpdateCompanionBuilder,
      (CitaAdjunto, $$CitaAdjuntosTableReferences),
      CitaAdjunto,
      PrefetchHooks Function({bool citaId})
    >;
typedef $$HorariosBaseTableCreateCompanionBuilder =
    HorariosBaseCompanion Function({
      Value<int> id,
      required int diaSemana,
      required int horaInicioMinutos,
      required int horaFinMinutos,
      Value<bool> abierto,
    });
typedef $$HorariosBaseTableUpdateCompanionBuilder =
    HorariosBaseCompanion Function({
      Value<int> id,
      Value<int> diaSemana,
      Value<int> horaInicioMinutos,
      Value<int> horaFinMinutos,
      Value<bool> abierto,
    });

class $$HorariosBaseTableFilterComposer
    extends Composer<_$BaseDeDatos, $HorariosBaseTable> {
  $$HorariosBaseTableFilterComposer({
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

  ColumnFilters<int> get diaSemana => $composableBuilder(
    column: $table.diaSemana,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get horaInicioMinutos => $composableBuilder(
    column: $table.horaInicioMinutos,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get horaFinMinutos => $composableBuilder(
    column: $table.horaFinMinutos,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get abierto => $composableBuilder(
    column: $table.abierto,
    builder: (column) => ColumnFilters(column),
  );
}

class $$HorariosBaseTableOrderingComposer
    extends Composer<_$BaseDeDatos, $HorariosBaseTable> {
  $$HorariosBaseTableOrderingComposer({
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

  ColumnOrderings<int> get diaSemana => $composableBuilder(
    column: $table.diaSemana,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get horaInicioMinutos => $composableBuilder(
    column: $table.horaInicioMinutos,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get horaFinMinutos => $composableBuilder(
    column: $table.horaFinMinutos,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get abierto => $composableBuilder(
    column: $table.abierto,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$HorariosBaseTableAnnotationComposer
    extends Composer<_$BaseDeDatos, $HorariosBaseTable> {
  $$HorariosBaseTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get diaSemana =>
      $composableBuilder(column: $table.diaSemana, builder: (column) => column);

  GeneratedColumn<int> get horaInicioMinutos => $composableBuilder(
    column: $table.horaInicioMinutos,
    builder: (column) => column,
  );

  GeneratedColumn<int> get horaFinMinutos => $composableBuilder(
    column: $table.horaFinMinutos,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get abierto =>
      $composableBuilder(column: $table.abierto, builder: (column) => column);
}

class $$HorariosBaseTableTableManager
    extends
        RootTableManager<
          _$BaseDeDatos,
          $HorariosBaseTable,
          HorarioDia,
          $$HorariosBaseTableFilterComposer,
          $$HorariosBaseTableOrderingComposer,
          $$HorariosBaseTableAnnotationComposer,
          $$HorariosBaseTableCreateCompanionBuilder,
          $$HorariosBaseTableUpdateCompanionBuilder,
          (
            HorarioDia,
            BaseReferences<_$BaseDeDatos, $HorariosBaseTable, HorarioDia>,
          ),
          HorarioDia,
          PrefetchHooks Function()
        > {
  $$HorariosBaseTableTableManager(_$BaseDeDatos db, $HorariosBaseTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$HorariosBaseTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$HorariosBaseTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$HorariosBaseTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> diaSemana = const Value.absent(),
                Value<int> horaInicioMinutos = const Value.absent(),
                Value<int> horaFinMinutos = const Value.absent(),
                Value<bool> abierto = const Value.absent(),
              }) => HorariosBaseCompanion(
                id: id,
                diaSemana: diaSemana,
                horaInicioMinutos: horaInicioMinutos,
                horaFinMinutos: horaFinMinutos,
                abierto: abierto,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int diaSemana,
                required int horaInicioMinutos,
                required int horaFinMinutos,
                Value<bool> abierto = const Value.absent(),
              }) => HorariosBaseCompanion.insert(
                id: id,
                diaSemana: diaSemana,
                horaInicioMinutos: horaInicioMinutos,
                horaFinMinutos: horaFinMinutos,
                abierto: abierto,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$HorariosBaseTable, HorarioDia>(table),
                  BaseReferences<_$BaseDeDatos, $HorariosBaseTable, HorarioDia>(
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

typedef $$HorariosBaseTableProcessedTableManager =
    ProcessedTableManager<
      _$BaseDeDatos,
      $HorariosBaseTable,
      HorarioDia,
      $$HorariosBaseTableFilterComposer,
      $$HorariosBaseTableOrderingComposer,
      $$HorariosBaseTableAnnotationComposer,
      $$HorariosBaseTableCreateCompanionBuilder,
      $$HorariosBaseTableUpdateCompanionBuilder,
      (
        HorarioDia,
        BaseReferences<_$BaseDeDatos, $HorariosBaseTable, HorarioDia>,
      ),
      HorarioDia,
      PrefetchHooks Function()
    >;
typedef $$BloqueosTableCreateCompanionBuilder = BloqueosCompanion Function({
  Value<int> id,
  required DateTime inicio,
  required DateTime fin,
  Value<String?> motivo,
  Value<String?> serieId,
  Value<bool> todoElDia,
});
typedef $$BloqueosTableUpdateCompanionBuilder = BloqueosCompanion Function({
  Value<int> id,
  Value<DateTime> inicio,
  Value<DateTime> fin,
  Value<String?> motivo,
  Value<String?> serieId,
  Value<bool> todoElDia,
});

class $$BloqueosTableFilterComposer
    extends Composer<_$BaseDeDatos, $BloqueosTable> {
  $$BloqueosTableFilterComposer({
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

  ColumnFilters<DateTime> get inicio => $composableBuilder(
    column: $table.inicio,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get fin => $composableBuilder(
    column: $table.fin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get motivo => $composableBuilder(
    column: $table.motivo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serieId => $composableBuilder(
    column: $table.serieId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get todoElDia => $composableBuilder(
    column: $table.todoElDia,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BloqueosTableOrderingComposer
    extends Composer<_$BaseDeDatos, $BloqueosTable> {
  $$BloqueosTableOrderingComposer({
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

  ColumnOrderings<DateTime> get inicio => $composableBuilder(
    column: $table.inicio,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get fin => $composableBuilder(
    column: $table.fin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get motivo => $composableBuilder(
    column: $table.motivo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serieId => $composableBuilder(
    column: $table.serieId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get todoElDia => $composableBuilder(
    column: $table.todoElDia,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BloqueosTableAnnotationComposer
    extends Composer<_$BaseDeDatos, $BloqueosTable> {
  $$BloqueosTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get inicio =>
      $composableBuilder(column: $table.inicio, builder: (column) => column);

  GeneratedColumn<DateTime> get fin =>
      $composableBuilder(column: $table.fin, builder: (column) => column);

  GeneratedColumn<String> get motivo =>
      $composableBuilder(column: $table.motivo, builder: (column) => column);

  GeneratedColumn<String> get serieId =>
      $composableBuilder(column: $table.serieId, builder: (column) => column);

  GeneratedColumn<bool> get todoElDia =>
      $composableBuilder(column: $table.todoElDia, builder: (column) => column);
}

class $$BloqueosTableTableManager
    extends
        RootTableManager<
          _$BaseDeDatos,
          $BloqueosTable,
          Bloqueo,
          $$BloqueosTableFilterComposer,
          $$BloqueosTableOrderingComposer,
          $$BloqueosTableAnnotationComposer,
          $$BloqueosTableCreateCompanionBuilder,
          $$BloqueosTableUpdateCompanionBuilder,
          (Bloqueo, BaseReferences<_$BaseDeDatos, $BloqueosTable, Bloqueo>),
          Bloqueo,
          PrefetchHooks Function()
        > {
  $$BloqueosTableTableManager(_$BaseDeDatos db, $BloqueosTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BloqueosTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BloqueosTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BloqueosTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<DateTime> inicio = const Value.absent(),
                Value<DateTime> fin = const Value.absent(),
                Value<String?> motivo = const Value.absent(),
                Value<String?> serieId = const Value.absent(),
                Value<bool> todoElDia = const Value.absent(),
              }) => BloqueosCompanion(
                id: id,
                inicio: inicio,
                fin: fin,
                motivo: motivo,
                serieId: serieId,
                todoElDia: todoElDia,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required DateTime inicio,
                required DateTime fin,
                Value<String?> motivo = const Value.absent(),
                Value<String?> serieId = const Value.absent(),
                Value<bool> todoElDia = const Value.absent(),
              }) => BloqueosCompanion.insert(
                id: id,
                inicio: inicio,
                fin: fin,
                motivo: motivo,
                serieId: serieId,
                todoElDia: todoElDia,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BloqueosTable, Bloqueo>(table),
                  BaseReferences<_$BaseDeDatos, $BloqueosTable, Bloqueo>(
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

typedef $$BloqueosTableProcessedTableManager =
    ProcessedTableManager<
      _$BaseDeDatos,
      $BloqueosTable,
      Bloqueo,
      $$BloqueosTableFilterComposer,
      $$BloqueosTableOrderingComposer,
      $$BloqueosTableAnnotationComposer,
      $$BloqueosTableCreateCompanionBuilder,
      $$BloqueosTableUpdateCompanionBuilder,
      (Bloqueo, BaseReferences<_$BaseDeDatos, $BloqueosTable, Bloqueo>),
      Bloqueo,
      PrefetchHooks Function()
    >;
typedef $$PremiosTableCreateCompanionBuilder = PremiosCompanion Function({
  Value<int> id,
  required int clienteId,
  required int promocionId,
  required DateTime ganadoEl,
  Value<int?> citaGanadaId,
  Value<DateTime?> cicloDesdeAnterior,
  Value<DateTime?> reclamadoEl,
  Value<int?> citaReclamoId,
});
typedef $$PremiosTableUpdateCompanionBuilder = PremiosCompanion Function({
  Value<int> id,
  Value<int> clienteId,
  Value<int> promocionId,
  Value<DateTime> ganadoEl,
  Value<int?> citaGanadaId,
  Value<DateTime?> cicloDesdeAnterior,
  Value<DateTime?> reclamadoEl,
  Value<int?> citaReclamoId,
});

final class $$PremiosTableReferences
    extends BaseReferences<_$BaseDeDatos, $PremiosTable, Premio> {
  $$PremiosTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ClientesTable _clienteIdTable(_$BaseDeDatos db) =>
      db.clientes.createAlias('premios__cliente_id__clientes__id');

  $$ClientesTableProcessedTableManager get clienteId {
    final $_column = $_itemColumn<int>('cliente_id')!;

    final manager = $$ClientesTableTableManager(
      $_db,
      $_db.clientes,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_clienteIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $PromocionesTable _promocionIdTable(_$BaseDeDatos db) =>
      db.promociones.createAlias('premios__promocion_id__promociones__id');

  $$PromocionesTableProcessedTableManager get promocionId {
    final $_column = $_itemColumn<int>('promocion_id')!;

    final manager = $$PromocionesTableTableManager(
      $_db,
      $_db.promociones,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_promocionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $CitasTable _citaGanadaIdTable(_$BaseDeDatos db) =>
      db.citas.createAlias('premios__cita_ganada_id__citas__id');

  $$CitasTableProcessedTableManager? get citaGanadaId {
    final $_column = $_itemColumn<int>('cita_ganada_id');
    if ($_column == null) return null;
    final manager = $$CitasTableTableManager(
      $_db,
      $_db.citas,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_citaGanadaIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $CitasTable _citaReclamoIdTable(_$BaseDeDatos db) =>
      db.citas.createAlias('premios__cita_reclamo_id__citas__id');

  $$CitasTableProcessedTableManager? get citaReclamoId {
    final $_column = $_itemColumn<int>('cita_reclamo_id');
    if ($_column == null) return null;
    final manager = $$CitasTableTableManager(
      $_db,
      $_db.citas,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_citaReclamoIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$PremiosTableFilterComposer
    extends Composer<_$BaseDeDatos, $PremiosTable> {
  $$PremiosTableFilterComposer({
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

  ColumnFilters<DateTime> get ganadoEl => $composableBuilder(
    column: $table.ganadoEl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get cicloDesdeAnterior => $composableBuilder(
    column: $table.cicloDesdeAnterior,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get reclamadoEl => $composableBuilder(
    column: $table.reclamadoEl,
    builder: (column) => ColumnFilters(column),
  );

  $$ClientesTableFilterComposer get clienteId {
    final $$ClientesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.clienteId,
      referencedTable: $db.clientes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ClientesTableFilterComposer(
            $db: $db,
            $table: $db.clientes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$PromocionesTableFilterComposer get promocionId {
    final $$PromocionesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.promocionId,
      referencedTable: $db.promociones,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PromocionesTableFilterComposer(
            $db: $db,
            $table: $db.promociones,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CitasTableFilterComposer get citaGanadaId {
    final $$CitasTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.citaGanadaId,
      referencedTable: $db.citas,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CitasTableFilterComposer(
            $db: $db,
            $table: $db.citas,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CitasTableFilterComposer get citaReclamoId {
    final $$CitasTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.citaReclamoId,
      referencedTable: $db.citas,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CitasTableFilterComposer(
            $db: $db,
            $table: $db.citas,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PremiosTableOrderingComposer
    extends Composer<_$BaseDeDatos, $PremiosTable> {
  $$PremiosTableOrderingComposer({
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

  ColumnOrderings<DateTime> get ganadoEl => $composableBuilder(
    column: $table.ganadoEl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get cicloDesdeAnterior => $composableBuilder(
    column: $table.cicloDesdeAnterior,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get reclamadoEl => $composableBuilder(
    column: $table.reclamadoEl,
    builder: (column) => ColumnOrderings(column),
  );

  $$ClientesTableOrderingComposer get clienteId {
    final $$ClientesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.clienteId,
      referencedTable: $db.clientes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ClientesTableOrderingComposer(
            $db: $db,
            $table: $db.clientes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$PromocionesTableOrderingComposer get promocionId {
    final $$PromocionesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.promocionId,
      referencedTable: $db.promociones,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PromocionesTableOrderingComposer(
            $db: $db,
            $table: $db.promociones,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CitasTableOrderingComposer get citaGanadaId {
    final $$CitasTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.citaGanadaId,
      referencedTable: $db.citas,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CitasTableOrderingComposer(
            $db: $db,
            $table: $db.citas,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CitasTableOrderingComposer get citaReclamoId {
    final $$CitasTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.citaReclamoId,
      referencedTable: $db.citas,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CitasTableOrderingComposer(
            $db: $db,
            $table: $db.citas,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PremiosTableAnnotationComposer
    extends Composer<_$BaseDeDatos, $PremiosTable> {
  $$PremiosTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get ganadoEl =>
      $composableBuilder(column: $table.ganadoEl, builder: (column) => column);

  GeneratedColumn<DateTime> get cicloDesdeAnterior => $composableBuilder(
    column: $table.cicloDesdeAnterior,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get reclamadoEl => $composableBuilder(
    column: $table.reclamadoEl,
    builder: (column) => column,
  );

  $$ClientesTableAnnotationComposer get clienteId {
    final $$ClientesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.clienteId,
      referencedTable: $db.clientes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ClientesTableAnnotationComposer(
            $db: $db,
            $table: $db.clientes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$PromocionesTableAnnotationComposer get promocionId {
    final $$PromocionesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.promocionId,
      referencedTable: $db.promociones,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PromocionesTableAnnotationComposer(
            $db: $db,
            $table: $db.promociones,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CitasTableAnnotationComposer get citaGanadaId {
    final $$CitasTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.citaGanadaId,
      referencedTable: $db.citas,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CitasTableAnnotationComposer(
            $db: $db,
            $table: $db.citas,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CitasTableAnnotationComposer get citaReclamoId {
    final $$CitasTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.citaReclamoId,
      referencedTable: $db.citas,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CitasTableAnnotationComposer(
            $db: $db,
            $table: $db.citas,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PremiosTableTableManager
    extends
        RootTableManager<
          _$BaseDeDatos,
          $PremiosTable,
          Premio,
          $$PremiosTableFilterComposer,
          $$PremiosTableOrderingComposer,
          $$PremiosTableAnnotationComposer,
          $$PremiosTableCreateCompanionBuilder,
          $$PremiosTableUpdateCompanionBuilder,
          (Premio, $$PremiosTableReferences),
          Premio,
          PrefetchHooks Function({
            bool clienteId,
            bool promocionId,
            bool citaGanadaId,
            bool citaReclamoId,
          })
        > {
  $$PremiosTableTableManager(_$BaseDeDatos db, $PremiosTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PremiosTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PremiosTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PremiosTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> clienteId = const Value.absent(),
                Value<int> promocionId = const Value.absent(),
                Value<DateTime> ganadoEl = const Value.absent(),
                Value<int?> citaGanadaId = const Value.absent(),
                Value<DateTime?> cicloDesdeAnterior = const Value.absent(),
                Value<DateTime?> reclamadoEl = const Value.absent(),
                Value<int?> citaReclamoId = const Value.absent(),
              }) => PremiosCompanion(
                id: id,
                clienteId: clienteId,
                promocionId: promocionId,
                ganadoEl: ganadoEl,
                citaGanadaId: citaGanadaId,
                cicloDesdeAnterior: cicloDesdeAnterior,
                reclamadoEl: reclamadoEl,
                citaReclamoId: citaReclamoId,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int clienteId,
                required int promocionId,
                required DateTime ganadoEl,
                Value<int?> citaGanadaId = const Value.absent(),
                Value<DateTime?> cicloDesdeAnterior = const Value.absent(),
                Value<DateTime?> reclamadoEl = const Value.absent(),
                Value<int?> citaReclamoId = const Value.absent(),
              }) => PremiosCompanion.insert(
                id: id,
                clienteId: clienteId,
                promocionId: promocionId,
                ganadoEl: ganadoEl,
                citaGanadaId: citaGanadaId,
                cicloDesdeAnterior: cicloDesdeAnterior,
                reclamadoEl: reclamadoEl,
                citaReclamoId: citaReclamoId,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PremiosTable, Premio>(table),
                  $$PremiosTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                clienteId = false,
                promocionId = false,
                citaGanadaId = false,
                citaReclamoId = false,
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
                        if (clienteId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.clienteId,
                            referencedTable: $$PremiosTableReferences
                                ._clienteIdTable(db),
                            referencedColumn: $$PremiosTableReferences
                                ._clienteIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (promocionId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.promocionId,
                            referencedTable: $$PremiosTableReferences
                                ._promocionIdTable(db),
                            referencedColumn: $$PremiosTableReferences
                                ._promocionIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (citaGanadaId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.citaGanadaId,
                            referencedTable: $$PremiosTableReferences
                                ._citaGanadaIdTable(db),
                            referencedColumn: $$PremiosTableReferences
                                ._citaGanadaIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (citaReclamoId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.citaReclamoId,
                            referencedTable: $$PremiosTableReferences
                                ._citaReclamoIdTable(db),
                            referencedColumn: $$PremiosTableReferences
                                ._citaReclamoIdTable(db)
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

typedef $$PremiosTableProcessedTableManager =
    ProcessedTableManager<
      _$BaseDeDatos,
      $PremiosTable,
      Premio,
      $$PremiosTableFilterComposer,
      $$PremiosTableOrderingComposer,
      $$PremiosTableAnnotationComposer,
      $$PremiosTableCreateCompanionBuilder,
      $$PremiosTableUpdateCompanionBuilder,
      (Premio, $$PremiosTableReferences),
      Premio,
      PrefetchHooks Function({
        bool clienteId,
        bool promocionId,
        bool citaGanadaId,
        bool citaReclamoId,
      })
    >;
typedef $$AjustesTableCreateCompanionBuilder = AjustesCompanion Function({
  required String clave,
  required String valor,
  Value<int> rowid,
});
typedef $$AjustesTableUpdateCompanionBuilder = AjustesCompanion Function({
  Value<String> clave,
  Value<String> valor,
  Value<int> rowid,
});

class $$AjustesTableFilterComposer
    extends Composer<_$BaseDeDatos, $AjustesTable> {
  $$AjustesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get clave => $composableBuilder(
    column: $table.clave,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get valor => $composableBuilder(
    column: $table.valor,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AjustesTableOrderingComposer
    extends Composer<_$BaseDeDatos, $AjustesTable> {
  $$AjustesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get clave => $composableBuilder(
    column: $table.clave,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get valor => $composableBuilder(
    column: $table.valor,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AjustesTableAnnotationComposer
    extends Composer<_$BaseDeDatos, $AjustesTable> {
  $$AjustesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get clave =>
      $composableBuilder(column: $table.clave, builder: (column) => column);

  GeneratedColumn<String> get valor =>
      $composableBuilder(column: $table.valor, builder: (column) => column);
}

class $$AjustesTableTableManager
    extends
        RootTableManager<
          _$BaseDeDatos,
          $AjustesTable,
          Ajuste,
          $$AjustesTableFilterComposer,
          $$AjustesTableOrderingComposer,
          $$AjustesTableAnnotationComposer,
          $$AjustesTableCreateCompanionBuilder,
          $$AjustesTableUpdateCompanionBuilder,
          (Ajuste, BaseReferences<_$BaseDeDatos, $AjustesTable, Ajuste>),
          Ajuste,
          PrefetchHooks Function()
        > {
  $$AjustesTableTableManager(_$BaseDeDatos db, $AjustesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AjustesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AjustesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AjustesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> clave = const Value.absent(),
            Value<String> valor = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => AjustesCompanion(clave: clave, valor: valor, rowid: rowid),
          createCompanionCallback:
              ({
                required String clave,
                required String valor,
                Value<int> rowid = const Value.absent(),
              }) => AjustesCompanion.insert(
                clave: clave,
                valor: valor,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AjustesTable, Ajuste>(table),
                  BaseReferences<_$BaseDeDatos, $AjustesTable, Ajuste>(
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

typedef $$AjustesTableProcessedTableManager =
    ProcessedTableManager<
      _$BaseDeDatos,
      $AjustesTable,
      Ajuste,
      $$AjustesTableFilterComposer,
      $$AjustesTableOrderingComposer,
      $$AjustesTableAnnotationComposer,
      $$AjustesTableCreateCompanionBuilder,
      $$AjustesTableUpdateCompanionBuilder,
      (Ajuste, BaseReferences<_$BaseDeDatos, $AjustesTable, Ajuste>),
      Ajuste,
      PrefetchHooks Function()
    >;

class $BaseDeDatosManager {
  final _$BaseDeDatos _db;
  $BaseDeDatosManager(this._db);
  $$PromocionesTableTableManager get promociones =>
      $$PromocionesTableTableManager(_db, _db.promociones);
  $$ClientesTableTableManager get clientes =>
      $$ClientesTableTableManager(_db, _db.clientes);
  $$ServiciosTableTableManager get servicios =>
      $$ServiciosTableTableManager(_db, _db.servicios);
  $$CitasTableTableManager get citas =>
      $$CitasTableTableManager(_db, _db.citas);
  $$CitaServiciosTableTableManager get citaServicios =>
      $$CitaServiciosTableTableManager(_db, _db.citaServicios);
  $$CitaAdjuntosTableTableManager get citaAdjuntos =>
      $$CitaAdjuntosTableTableManager(_db, _db.citaAdjuntos);
  $$HorariosBaseTableTableManager get horariosBase =>
      $$HorariosBaseTableTableManager(_db, _db.horariosBase);
  $$BloqueosTableTableManager get bloqueos =>
      $$BloqueosTableTableManager(_db, _db.bloqueos);
  $$PremiosTableTableManager get premios =>
      $$PremiosTableTableManager(_db, _db.premios);
  $$AjustesTableTableManager get ajustes =>
      $$AjustesTableTableManager(_db, _db.ajustes);
}
