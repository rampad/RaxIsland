<div align="center">

# 🏝️ RaxIsland

**[English](README.md) · Español**

**Una isla dinámica para el notch de tu Mac, con una mascota pixel art que vive tu día de desarrollo.**

Te avisa cuando termina un build, cuando Claude Code acaba o te necesita, y cuando el Mac va forzado,
todo sin salir de la barra de menús.

![Panel de RaxIsland abierto](docs/panel.png)

<img src="docs/estados.gif" alt="La mascota en distintos estados de ánimo" width="560">

![macOS 14+](https://img.shields.io/badge/macOS-14%2B-black?logo=apple)
![Swift](https://img.shields.io/badge/Swift-5.9-F05138?logo=swift&logoColor=white)
![Sin dependencias](https://img.shields.io/badge/dependencias-0-brightgreen)
![Licencia MIT](https://img.shields.io/badge/licencia-MIT-blue)

[raxorin.com/raxisland](https://raxorin.com/raxisland/)

</div>

---

## ✨ Qué hace

- 🐱 **Una mascota que reacciona.** Gato, fantasma, rana, robot o pulpo, en seis colores. Se pone a trabajar mientras Claude responde, celebra con confeti si encadenas tres builds buenos, echa humo con tres fallos seguidos, se duerme si te vas y bosteza de madrugada. Si le haces clic, le das un mimo. ♥
- 🔔 **Avisos en el notch.** Cuando un comando largo termina, la isla se despliega con el resultado. Si llegan varios, hacen cola (`+2`). Si ya estás mirando la terminal, el aviso se guarda sin interrumpirte.
- 🤖 **Integración con Claude Code.** Muestra el turno en curso con un cronómetro y te avisa al terminar o cuando Claude pide permiso.
- 💓 **Salud del sistema de un vistazo.** Un punto que late más rápido cuanto más CPU se usa, y un halo cuando el Mac va forzado. Al abrir el panel ves CPU, presión de memoria, batería y temperatura.
- 🪶 **Ligera.** Las animaciones se pausan con la pantalla apagada o bloqueada, el ratón se sigue por eventos (no por sondeo) y respeta "Reducir movimiento".

<p align="center"><img src="docs/aviso.png" alt="Aviso de un build terminado" width="820"></p>

En reposo, la isla se camufla con el notch: la mascota a un lado y el latido al otro.

<p align="center"><img src="docs/reposo.png" alt="RaxIsland en reposo" width="820"></p>

## 📦 Instalación

Necesitas macOS 14 o posterior y las herramientas de Swift (`xcode-select --install` basta, no hace falta Xcode).

```sh
git clone https://github.com/rampad/RaxIsland.git
cd RaxIsland
scripts/install.sh
```

Esto compila RaxIsland, la instala en `~/Applications/RaxIsland.app` y crea el comando `raxisland` en `~/.local/bin`, sin sudo. Para quitarla, usa `scripts/install.sh --uninstall`.

> Funciona también en Macs sin notch: RaxIsland dibuja uno del alto de la barra de menús.

## 🚀 Uso

### Desde la terminal

```sh
raxisland run -- cargo build --release   # ejecuta y avisa al terminar (éxito o fallo)
raxisland notify "Despliegue listo" --kind success --body "v1.2 en producción"
raxisland config                         # muestra qué ajustes está usando el CLI
```

### Aviso automático para comandos largos (zsh)

Añade esto a `~/.zshrc`:

```sh
source ~/Applications/RaxIsland.app/Contents/Resources/raxisland.zsh
```

Cualquier comando que tarde más de 15 s (se cambia en los ajustes) te avisará al terminar. Los programas interactivos como `vim`, `ssh`, `less`, `htop`, los REPLs y los `npm run dev` se ignoran solos, y Ctrl-C no cuenta como fallo. Para ignorar más:

```sh
RAXISLAND_IGNORE+=(k9s)                    # programas
RAXISLAND_IGNORE_PATTERNS+=('make watch*') # patrones de comando completo
source ~/Applications/RaxIsland.app/Contents/Resources/raxisland.zsh
```

### Claude Code

Añade estos hooks a `~/.claude/settings.json`:

```json
{
  "hooks": {
    "UserPromptSubmit": [{ "hooks": [{ "type": "command", "timeout": 5,
      "command": "\"$HOME/Applications/RaxIsland.app/Contents/MacOS/RaxIsland\" claude-hook 2>/dev/null || true" }] }],
    "Stop": [{ "hooks": [{ "type": "command", "timeout": 5,
      "command": "\"$HOME/Applications/RaxIsland.app/Contents/MacOS/RaxIsland\" claude-hook 2>/dev/null || true" }] }],
    "Notification": [{ "hooks": [{ "type": "command", "timeout": 5,
      "command": "\"$HOME/Applications/RaxIsland.app/Contents/MacOS/RaxIsland\" claude-hook 2>/dev/null || true" }] }]
  }
}
```

La mascota se pone a trabajar en cuanto envías un mensaje. Te avisa si el turno duró más del mínimo y cuando Claude necesita permiso.

### Ajustes

Pasa el ratón por el notch y pulsa ⚙︎, o vuelve a abrir RaxIsland.app. Desde ahí eliges la especie, el color y el nombre de la mascota, cuánto tarda en dormirse, el mínimo de segundos para avisar, el sonido, las alertas del sistema y si RaxIsland se abre al iniciar sesión.

## 🛠️ Desarrollo

```sh
scripts/build.sh     # compila y empaqueta build/RaxIsland.app
scripts/test.sh      # tests de Swift Testing + tests del hook de zsh
scripts/install.sh   # compila e instala la versión actual
```

```
Sources/RaxIsland/
├── main.swift          un solo binario: la app o el CLI según los argumentos
├── AppDelegate.swift   panel sobre el notch, ratón, pantalla apagada/bloqueada
├── IslandModel.swift   estado: modo de la isla, ánimo, cola de avisos, tareas, rachas
├── NotchView.swift     forma del notch, latido, aviso y panel abierto
├── PetView.swift       sprites 14×10 y animaciones de cada estado
├── SystemMonitor.swift CPU, memoria, batería, temperatura, actividad
├── CLI.swift           notify · run · shell-done · claude-hook · config
├── DevEvent.swift      avisos entre procesos (DistributedNotificationCenter)
└── Settings.swift      ventana de ajustes
```

El CLI y la app se hablan con `DistributedNotificationCenter`, así que no hay servidor, puerto ni dependencias. Si RaxIsland está cerrada, el CLI recurre a una notificación normal de macOS.

## 📄 Licencia

MIT, consulta [LICENSE](LICENSE).
