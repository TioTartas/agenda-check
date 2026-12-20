// Lo que solo existe en un navegador. En Android estas funciones no hacen nada.
export 'navegador_nativo.dart'
    if (dart.library.js_interop) 'navegador_web.dart';
