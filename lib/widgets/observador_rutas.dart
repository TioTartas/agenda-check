import 'package:material_ui/material_ui.dart';

/// Observador global de rutas. Lo registra el MaterialApp y lo usan las
/// pantallas que necesitan saber cuándo vuelven a quedar visibles (RouteAware).
final RouteObserver<ModalRoute<void>> observadorRutas =
    RouteObserver<ModalRoute<void>>();
