<p align="center">
  <img src="docs/icono.png" width="96" alt="Ícono de Sismógrafo Perú">
</p>

<h1 align="center">Sismógrafo Perú</h1>

<p align="center">
  App para Android que convierte tu celular en un sismógrafo: mide vibraciones con el acelerómetro,
  las grafica en tiempo real y registra los temblores que detecta.
</p>

<p align="center">
  <a href="https://github.com/DGO2022/sismografo-peru-celular/actions/workflows/app.yml"><img src="https://github.com/DGO2022/sismografo-peru-celular/actions/workflows/app.yml/badge.svg" alt="Estado del CI"></a>
  <img src="https://img.shields.io/badge/Flutter-3.50-02569B?logo=flutter" alt="Flutter 3.50">
  <img src="https://img.shields.io/badge/Android-APK-3DDC84?logo=android&logoColor=white" alt="Android">
</p>

> **Importante:** es una herramienta educativa. **No reemplaza las alertas oficiales.** En Perú, el reporte
> oficial de cada sismo lo da el [Instituto Geofísico del Perú (IGP)](https://www.gob.pe/institucion/igp/pages/8066-consultar-ultimo-sismo-en-peru)
> y las alertas de emergencia llegan al celular por el **SISMATE** del MTC.

## Descargar e instalar

1. Desde el celular, abre la [última versión](https://github.com/DGO2022/sismografo-peru-celular/releases/latest)
   y toca **`sismografo-peru.apk`**.
2. Si Android lo pide, permite **"Instalar apps desconocidas"** para el navegador.
3. Abre el archivo descargado y toca **Instalar**.

Cada cambio que llega a `main` genera un APK nuevo de forma automática (GitHub Actions → Releases).

## Qué hace

- **Sismógrafo en vivo:** gráfico de los ejes X, Y y Z de los últimos 10 segundos, a unas 50 lecturas por segundo.
- **Detección de temblores** con el método **STA/LTA**, el mismo de los sismógrafos profesionales.
- **Menos falsas alarmas:** ignora los golpes cortos (un golpe a la mesa, un portazo) y corta a los 2 minutos
  una vibración que no termina, como caminar con el celular en la mano.
- **Intensidad estimada** en la escala de Mercalli Modificada (I a X).
- **Registro de vibraciones** guardado en el celular, exportable como CSV para Excel o Google Sheets.
- **Modo demostración:** un sismo simulado (onda P y onda S) para probar la app sin esperar un temblor.
- **Sismos recientes en Perú** de los últimos 7 días, con hora de Perú, profundidad y distancia a Lima.
- **Información útil:** qué hacer durante un sismo, alertas oficiales y teléfonos de emergencia.
- Recuerda la sensibilidad elegida. Pantalla siempre encendida mientras mide, tema claro y oscuro.

## Cómo funciona

| Paso | Qué se hace |
|---|---|
| 1. Lectura | El acelerómetro entrega la aceleración en m/s² en tres ejes (incluye la gravedad). |
| 2. Filtro | Un **filtro pasa altos** de 0.5 Hz quita la gravedad y los movimientos lentos; queda solo la vibración. |
| 3. Detección | **STA/LTA:** compara la energía de los últimos 0.5 s con la de los últimos 10 s. Si sube varias veces (3.5 veces en sensibilidad media), empieza un evento; termina cuando vuelve la calma o a los 2 minutos. |
| 4. Filtro de golpes | Solo se guarda el evento si la sacudida fuerte dura al menos medio segundo. Un sismo sacude varios segundos; un golpe, una fracción. |
| 5. Intensidad | Con la aceleración pico se estima la intensidad Mercalli con la relación de **Wald et al. (1999)**. |

La intensidad es solo una referencia: el celular mide su propia vibración, no la del suelo. Para medir
mejor, déjalo sobre una superficie firme y plana, sin tocarlo.

Los sismos recientes vienen del catálogo público del **USGS** (Servicio Geológico de EE. UU.), filtrados
al territorio y mar de Perú. Para el dato oficial, la app enlaza la página del IGP.

## Estructura

```
lib/
├── main.dart                 # App y navegación (Sismógrafo, Sismos, Información)
├── tema.dart                 # Colores y tema (rojo Perú)
├── nucleo/                   # Lógica sin interfaz, con pruebas
│   ├── procesamiento.dart    # Filtro pasa altos, buffer, STA/LTA, intensidad Mercalli
│   ├── controlador.dart      # Une sensor, filtro y detector; estado de la pantalla
│   ├── fuentes.dart          # Acelerómetro real y señal de demostración
│   ├── simulador.dart        # Sismo sintético (ondas P y S)
│   ├── sismos_usgs.dart      # Consulta y traducción de sismos recientes
│   ├── registro.dart         # Guardado de vibraciones y exportación CSV
│   └── hora_peru.dart        # Hora de Perú (UTC−5)
├── pantallas/                # Las tres pantallas
└── widgets/grafico_senal.dart  # Gráfico del sismograma
test/                         # 59 pruebas: lógica, controlador y pantallas
```

## Desarrollo

Requisitos: [Flutter 3.50](https://docs.flutter.dev/get-started/install) y Android Studio (o el SDK de Android).

```bash
flutter pub get
flutter run            # con el celular conectado por USB y la depuración USB activa
flutter test           # pruebas
flutter analyze        # análisis estático
flutter build apk --release
```

El CI (`.github/workflows/app.yml`) revisa formato, análisis y pruebas en cada cambio, compila el APK y lo
publica en **Releases** cuando el cambio llega a `main`.

## Firma del APK (recomendado)

Sin configurar nada, el APK se firma con una llave de depuración que cambia en cada compilación, así que
para actualizar la app hay que desinstalar la anterior. Con tu propia llave, las actualizaciones se instalan
encima y te sirve para Play Store. El CI ya está listo: solo faltan los 4 secretos.

**1. Crea la llave en tu computadora** (`keytool` viene con Java y con Android Studio). Te pedirá una
contraseña y tus datos; anótala.

```bash
keytool -genkey -v -keystore sismografo.jks -keyalg RSA -keysize 2048 -validity 10000 -alias sismografo
```

**2. Conviértela a texto** para poder guardarla como secreto:

```bash
# Linux o macOS
base64 -w 0 sismografo.jks > sismografo.jks.txt
```

```powershell
# Windows (PowerShell)
[Convert]::ToBase64String([IO.File]::ReadAllBytes("sismografo.jks")) | Set-Content sismografo.jks.txt
```

**3. Guarda los secretos** en GitHub: **Settings → Secrets and variables → Actions → New repository secret**.

| Secreto | Valor |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | El contenido de `sismografo.jks.txt` |
| `ANDROID_KEYSTORE_PASSWORD` | La contraseña del almacén |
| `ANDROID_KEY_ALIAS` | `sismografo` |
| `ANDROID_KEY_PASSWORD` | La contraseña de la llave (si no pusiste otra, la misma del almacén) |

**4. Comprueba que funcionó.** En la siguiente compilación, el resumen de GitHub Actions muestra
"Firma del APK" con la llave usada y su huella SHA-256: con tu llave, la huella es la misma cada vez.
Si falta algún secreto o la contraseña no abre la llave, el CI se detiene y dice cuál revisar.
Con tu llave, el CI también genera el paquete `.aab` para Play Store (en los artefactos de la compilación).

La primera vez que instales un APK con tu llave tendrás que desinstalar la versión anterior; desde ahí,
las actualizaciones se instalan encima.

Guarda el archivo `.jks` y sus contraseñas en un lugar seguro: si los pierdes, no podrás publicar
actualizaciones con la misma firma. Nunca lo subas al repositorio (el `.gitignore` ya lo impide) y borra
`sismografo.jks.txt` cuando termines.

## Publicar en Play Store (siguiente paso)

1. Crear una cuenta en [Google Play Console](https://play.google.com/console) (pago único de US$25).
2. Compilar el paquete para la tienda: `flutter build appbundle --release` (con tu llave propia).
3. Las cuentas personales nuevas deben hacer una **prueba cerrada con al menos 12 personas durante 14 días**
   antes de publicar ([requisito de Google](https://support.google.com/googleplay/android-developer/answer/14151465)).
4. Completar la ficha (descripción, capturas, política de privacidad) y enviar a revisión.

Nota: Google está implementando la verificación de desarrolladores también para apps instaladas fuera de
Play Store. Empezó en septiembre de 2026 en algunos países y se ampliará durante 2027.

## Licencia

[MIT](LICENSE)
