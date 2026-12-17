# ProfileFlow

Abre enlaces HTTP y HTTPS en el perfil de navegador elegido. La primera elección puede crear una regla de dominio, subdominio, ruta o URL exacta. La prioridad va de la URL exacta a la ruta más larga, el subdominio y el dominio. Entre dos reglas equivalentes gana la más reciente.

## Descargas privadas · v1.1

Inicia sesión con una cuenta que tenga acceso al repositorio. En la [versión preliminar](https://github.com/AlbertoLinde/profile-flow/releases/tag/v1.1) encontrarás los dos paquetes y las [sumas SHA-256](https://github.com/AlbertoLinde/profile-flow/releases/download/v1.1/SHA256SUMS.txt). Los archivos «Source code» contienen el código fuente.

- **[macOS 14 o posterior](https://github.com/AlbertoLinde/profile-flow/releases/download/v1.1/ProfileFlow-macOS.zip)** · Descomprime el ZIP y mueve ProfileFlow.app a Aplicaciones. Funciona con Apple silicon e Intel. La firma es ad hoc y Apple aún no ha notarizado esta versión. Si macOS impide abrirla, puedes compilarla con Homebrew siguiendo las instrucciones de esta guía.
- **[Windows x64](https://github.com/AlbertoLinde/profile-flow/releases/download/v1.1/ProfileFlow-Windows-x64.zip)** · El ZIP contiene ProfileFlow.exe. Necesitas Edge o Chrome para mostrar la interfaz.

## Primera regla

Si usas dos cuentas de Slack, puedes abrir `studio.slack.com` en el perfil de trabajo y `friends.slack.com` en el personal.

1. Elige **Skip for now** para probar sin cambiar tu navegador. Copia un enlace del primer espacio y pulsa **⌥⌘L** en Mac o **Ctrl + Alt + L** en Windows.
2. Deja marcada **Remember my choice for**, elige **Subdomain** y abre el enlace en el perfil de trabajo. Repite con el otro espacio y el perfil personal. Si eliges **Domain**, la regla abarcará todos los espacios de Slack.
3. En **Settings → General → Make Default**, confirma HTTP y HTTPS para que ProfileFlow reciba enlaces desde otras aplicaciones. Los clics dentro de una pestaña pueden quedarse en el navegador.
4. Si prefieres elegir solo de vez en cuando, configura **Fallback profile** y selecciona **Only ask with ⌥ + click** en Mac o **Only ask with Alt + click** en Windows. Un clic normal aplicará la regla o usará el perfil de respaldo.

## Windows x64

1. Extrae el ZIP en una carpeta estable y abre **ProfileFlow.exe**. El ejecutable incluye la interfaz, el motor C# y la lista de sufijos. Usa .NET Framework y una ventana de aplicación de Edge o Chrome. Es una compilación local sin firma comercial.
2. En la bienvenida puedes elegir **Skip for now** para probar sin cambiar tu navegador. **Set as Default** registra ProfileFlow para tu usuario y abre Ajustes. Windows conserva la decisión final sobre HTTP y HTTPS.
3. Copia una URL y pulsa **Ctrl + Alt + L** para mostrar el selector. **Ctrl + Alt + R** abre las reglas y **Ctrl + Alt + P** pausa o reanuda. Si otro programa usa estos atajos, se pueden cambiar en Settings → Shortcuts.
4. La aplicación permanece en la bandeja del sistema. Para cerrarla elige **Quit ProfileFlow**. Para dejar de usarla como navegador, reasigna HTTP y HTTPS antes de mover el ejecutable.

Settings comprueba HTTP y HTTPS al recuperar el foco. Windows controla la posición del icono en la bandeja.

Los ajustes y las reglas están en %LOCALAPPDATA%\ProfileFlow\settings.json. El cliente usa una carpeta de navegador aislada en UI y un servidor local con puerto aleatorio, limitado a 127.0.0.1. El motor solo lanza ejecutables detectados localmente. Los perfiles de Chrome, Edge, Brave, Chromium, Vivaldi y Firefox se buscan al arrancar y al pulsar Rescan. Las iniciales sustituyen a las fotos e iconos en Windows. El estado de la última URL solo dura la sesión. El inicio automático se puede activar en Settings.

## Homebrew en macOS 14 o posterior

Para instalar desde el código fuente, usa un Mac con Xcode 16 o posterior seleccionado, Homebrew y Node.js 20 o posterior. Si ya estás en la raíz del proyecto, omite los dos primeros comandos.

```bash
git clone --branch v1.1 https://github.com/AlbertoLinde/profile-flow.git
cd profile-flow
bash Homebrew/install.sh
open /Applications/ProfileFlow.app
```

El script compila y comprueba la aplicación, prepara un tap local y ejecuta la instalación del Cask desde el ZIP recién generado. Al repetirlo, reinstala la copia gestionada por ese tap. Conserva el proyecto y su ZIP mientras uses el tap local. Cierra la aplicación antes de actualizarla. Para desinstalar, cambia primero el navegador predeterminado si usas ProfileFlow y ejecuta `brew uninstall --cask local/profileflow/profileflow`.

En Settings → General elige **Only ask with ⌥ + click** para abrir los enlaces con las reglas o el perfil de respaldo. Con una URL copiada, ⌥⌘L abre el selector.

### Distribución con un tap propio

El Cask local está probado. El tap público sigue pendiente. GitHub Actions compila la aplicación y comprueba la instalación, el arranque y la desinstalación. El flujo genera los archivos de distribución y deja la publicación en manos del responsable del proyecto.

Para distribución, en un Mac con certificado Developer ID Application y un perfil de notarytool ya configurado en el llavero, sustituye los valores de ejemplo y ejecuta

```bash
GITHUB_REPOSITORY=AlbertoLinde/profile-flow \
DEVELOPER_ID="Developer ID Application: NOMBRE (TEAMID)" \
NOTARY_PROFILE="PERFIL_DEL_LLAVERO" bash build-mac.sh
shasum -a 256 -c ProfileFlow-macOS.zip.sha256
```

El proceso firma la app, envía el paquete a Apple, adjunta el comprobante y vuelve a calcular el SHA-256 del ZIP final. Requiere Node para generar el Cask. Publica el ZIP y su archivo .sha256 con una etiqueta nueva que corresponda a la versión compilada. Conserva los archivos de la versión preliminar v1.1. Copia el archivo generado .derived/Casks/profileflow.rb en Casks/profileflow.rb del repositorio AlbertoLinde/homebrew-tap. El Cask debe corresponder al mismo ZIP. Después de publicar ambos, el comando de instalación será `brew install --cask AlbertoLinde/tap/profileflow`. Para futuras versiones actualiza MARKETING_VERSION y CURRENT_PROJECT_VERSION en Xcode y usa una nueva etiqueta v seguida de la versión.

## Compilación directa en macOS 14 o posterior

Abre **ProfileFlow.xcodeproj** con Xcode 16 o posterior y ejecuta el esquema ProfileFlow. También puedes usar el siguiente comando desde la raíz en un Mac con las herramientas de Xcode activas.

```bash
bash build-mac.sh --run
```

El script ejecuta las pruebas Swift, compila para Apple silicon e Intel, comprueba los recursos, verifica la firma local y empaqueta la app. Para distribuirla a terceros hace falta firmar con Developer ID y notarizar. Consulta la [ejecución de GitHub Actions](https://github.com/AlbertoLinde/profile-flow/actions/runs/50099867446) para ver las comprobaciones realizadas.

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
node Windows/EmbeddedTests.cjs
```

Las pruebas usan perfiles ficticios. El modo --fixture-stdio ejecuta el mismo controlador del programa sin abrir navegadores de destino, escribir preferencias, registrar atajos ni cambiar asociaciones. ViewsTests conecta Chromium con este controlador mediante mensajes JSON. Para el paquete compartido usa **swift test**.

## Recursos

El icono y las plantillas proceden del diseño facilitado. Se incluye el runtime de visualización que acompañaba a la exportación. Engine/public_suffix_list.dat contiene la lista Mozilla extraída de la distribución OpenJDK 21.0.12 local, con los marcadores binarios de sección eliminados. Consulta la licencia MPL 2.0 y el origen en Engine/public_suffix.md.
