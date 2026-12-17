# ProfileFlow

Abre enlaces HTTP y HTTPS en el perfil de navegador elegido. La primera elección puede crear una regla de dominio, subdominio, ruta o URL exacta. La prioridad va de la URL exacta a la ruta más larga, el subdominio y el dominio. Entre dos reglas equivalentes gana la más reciente.

## Windows x64

1. Extrae el ZIP en una carpeta estable y abre **Windows/ProfileFlow.exe**. El ejecutable incluye la interfaz, el motor C# y la lista de sufijos. Usa .NET Framework y una ventana de aplicación de Edge o Chrome. Es una compilación local sin firma comercial.
2. En la bienvenida puedes elegir **Skip for now** para probar sin cambiar tu navegador. **Set as Default** registra ProfileFlow para tu usuario y abre Ajustes. Windows conserva la decisión final sobre HTTP y HTTPS.
3. Copia una URL y pulsa **Ctrl + Alt + L** para mostrar el selector. **Ctrl + Alt + R** abre las reglas y **Ctrl + Alt + P** pausa o reanuda. Si otro programa usa estos atajos, se pueden cambiar en Settings → Shortcuts.
4. La aplicación permanece en la bandeja del sistema. Para cerrarla elige **Quit ProfileFlow**. Para dejar de usarla como navegador, reasigna HTTP y HTTPS antes de mover el ejecutable.

En **Settings → General → When no rule matches**, elige **Only ask with Alt + click**. Un clic usa la regla o el perfil de respaldo. Mantén Alt mientras Windows entrega el enlace para elegir otro perfil. Si la aplicación de origen intercepta Alt, copia el enlace y pulsa Ctrl + Alt + L. Settings comprueba HTTP y HTTPS al recuperar el foco. Windows controla la posición del icono en la bandeja.

Los ajustes y las reglas están en %LOCALAPPDATA%\ProfileFlow\settings.json. El cliente usa una carpeta de navegador aislada en UI y un servidor local con puerto aleatorio, limitado a 127.0.0.1. El motor solo lanza ejecutables detectados localmente. Los perfiles de Chrome, Edge, Brave, Chromium, Vivaldi y Firefox se buscan al arrancar y al pulsar Rescan. Las iniciales sustituyen a las fotos e iconos en Windows. El estado de la última URL solo dura la sesión. El inicio automático se puede activar en Settings.

## Homebrew en macOS 14 o posterior

Para instalar desde el código fuente, usa un Mac con Xcode 16 o posterior seleccionado, Homebrew y Node.js 20 o posterior. Desde la raíz de ProfileFlow ejecuta

```bash
bash Homebrew/install.sh
open /Applications/ProfileFlow.app
```

El script compila y comprueba la aplicación, prepara un tap local y ejecuta la instalación del Cask desde el ZIP recién generado. Al repetirlo, reinstala la copia gestionada por ese tap. Conserva el proyecto y su ZIP mientras uses el tap local. Cierra la aplicación antes de actualizarla. Para desinstalar, cambia primero el navegador predeterminado si usas ProfileFlow y ejecuta `brew uninstall --cask local/profileflow/profileflow`.

En Settings → General elige **Only ask with ⌥ + click** para abrir los enlaces con las reglas o el perfil de respaldo. Con una URL copiada, ⌥⌘L abre el selector.

### Distribución con un tap propio

El flujo manual de GitHub Actions comprueba la compilación local con firma ad hoc, la instalación y la desinstalación. Su artefacto incluye un Cask para la futura versión de GitHub. El flujo no publica nada. La firma ad hoc sirve para desarrollo y no acredita la identidad del distribuidor.

Para distribución, en un Mac con certificado Developer ID Application y un perfil de notarytool ya configurado en el llavero, sustituye los valores de ejemplo y ejecuta

```bash
GITHUB_REPOSITORY=USUARIO/ProfileFlow \
DEVELOPER_ID="Developer ID Application: NOMBRE (TEAMID)" \
NOTARY_PROFILE="PERFIL_DEL_LLAVERO" bash build-mac.sh
shasum -a 256 -c ProfileFlow-macOS.zip.sha256
```

El proceso firma la app, envía el paquete a Apple, adjunta el comprobante y vuelve a calcular el SHA-256 del ZIP final. Requiere Node para generar el Cask. Publica ese ZIP y su archivo .sha256 en la versión v1.1 del repositorio indicado. Copia el archivo generado .derived/Casks/profileflow.rb en Casks/profileflow.rb del repositorio USUARIO/homebrew-tap. El Cask debe corresponder al mismo ZIP. Después de publicar ambos, el comando de instalación será `brew install --cask USUARIO/tap/profileflow`. Para futuras versiones actualiza MARKETING_VERSION y CURRENT_PROJECT_VERSION en Xcode y usa una nueva etiqueta v seguida de la versión.

## Compilación directa en macOS 14 o posterior

Abre **ProfileFlow.xcodeproj** con Xcode 16 o posterior y ejecuta el esquema ProfileFlow. También puedes usar el siguiente comando desde la raíz en un Mac con las herramientas de Xcode activas.

```bash
bash build-mac.sh --run
```

El script ejecuta las pruebas Swift, compila para Apple silicon e Intel, comprueba los recursos, verifica la firma local y empaqueta la app. Para distribuirla a terceros hace falta firmar con Developer ID y notarizar. El repositorio incluye un flujo manual de GitHub Actions en .github/workflows/build.yml. No se ha publicado ni ejecutado en una cuenta externa.

El menú usa MenuBarExtra y el selector usa NSPanel. Las ventanas de gestión y bienvenida alojan vistas SwiftUI en NSWindow. La aplicación se ejecuta sin icono del Dock y sin App Sandbox para leer los perfiles. Usa ⌥⌘L, ⌥⌘R y ⌃⌥P. Safari se trata como un único perfil. No se anuncian espacios de Arc sin comprobar su automatización en un Mac. Firefox puede reutilizar un proceso abierto.

Las reglas y los nombres personalizados se guardan bajo ~/Library/Application Support/ProfileFlow. Las preferencias usan UserDefaults. Para mostrar iconos se solicita por HTTPS el favicon del dominio y, en caso necesario, la página raíz para localizar el icono. No se envían la ruta ni los parámetros del enlace al cargar el icono. El motor de coincidencias trabaja sin red. Usa una regla de URL exacta solo cuando quieras conservar también los parámetros de consulta. Los archivos de exportación pueden incluir URLs y nombres de perfil.

## Desarrollo en Windows con Swift

El paquete SwiftPM comparte el motor y sus pruebas entre macOS y Windows. El ejecutable portable emplea el motor C#. La compilación alternativa usa el mismo cliente con la función pf_best_rule de la biblioteca Swift a través de P/Invoke. El resto de integraciones Windows permanecen en C#. Se necesita Swift con el SDK de Windows, las herramientas C++ y Node para comprobar el puente.

```powershell
# Con Swift instalado
.\SwiftBridge\Build.ps1

# O instalar antes las herramientas oficiales mediante WinGet
.\SwiftBridge\Build.ps1 -InstallToolchain
```

La salida alternativa queda en dist-swift. Conserva la DLL junto al ejecutable y mantén instalado el runtime de Swift. Más información en https://www.swift.org/install/windows/. El SDK de SwiftUI y AppKit se compila en macOS.

## Comprobaciones reproducibles

```powershell
.\Windows\build.ps1
node Windows/MatcherTests.cjs
node Windows/HostTests.cjs Windows/ProfileFlow.exe
# Con playwright-core y su navegador Chromium disponibles
node Windows/ViewsTests.cjs
```

Las pruebas usan perfiles ficticios. El modo --fixture-stdio ejecuta el mismo controlador del programa sin abrir navegadores de destino, escribir preferencias, registrar atajos ni cambiar asociaciones. ViewsTests conecta Chromium con este controlador mediante mensajes JSON. Para el paquete compartido usa **swift test**.

## Diseño

- **SPEC.md** contiene la especificación original.
- **design/** incluye nueve capturas a 2× con los datos del diseño.
- **design/interactive/** contiene las nueve referencias que se pueden abrir en el navegador sin servidor. Los ejemplos de esta carpeta usan datos ficticios. Los modos oscuros resuelven los componentes importados y las filas de la tabla usan elementos con presentación CSS de tabla para conservar el bucle de la plantilla.
- **Windows/ui/** conserva las plantillas conectadas al cliente y adapta los atajos y nombres del sistema operativo. Los colores y componentes SwiftUI están en Mac/Theme.swift.

## Estado de validación

Pasaron 88 comparaciones de reglas, 4 comprobaciones de sufijos, 20 llamadas de prueba del cliente Windows y las interacciones con las seis pantallas. Los nueve diseños de referencia sin conexión produjeron capturas binarias idénticas a los PNG preparados con Chromium. Esta comparación no certifica el renderizado de SwiftUI ni la versión con perfiles reales.

En esta sesión de Windows no estuvieron disponibles Swift ni Xcode. Se prepararon 55 pruebas XCTest. Quedan por ejecutar esas pruebas, compilar el proyecto macOS y la DLL Swift, verificar VoiceOver, latencia, memoria y consumo en reposo. En el escritorio de Windows se comprobó la comunicación con Edge, el estado predeterminado de ambos protocolos, la apertura directa en Chrome y el selector desde el portapapeles. Los dos formatos de copia de seguridad guardan datos específicos de cada plataforma y no se garantiza importación cruzada.

## Recursos

El icono y las plantillas proceden del diseño facilitado. Se incluye el runtime de visualización que acompañaba a la exportación. Engine/public_suffix_list.dat contiene la lista Mozilla extraída de la distribución OpenJDK 21.0.12 local, con los marcadores binarios de sección eliminados. Consulta la licencia MPL 2.0 y el origen en Engine/public_suffix.md.
