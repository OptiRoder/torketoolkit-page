# TORKETOOLKIT.COM — WEB "DESLOP" & REFACTOR SPECIFICATION

> **Objetivo:** Refinar `torketoolkit.com` para eliminar patrones visuales genéricos de IA (*AI-slop*), reducir la fatiga de scroll en móvil, unificar la identidad de color Teal (mismo color de la `T` del logo) y corregir bugs de CSS detectados en auditoría visual.
> **Estética objetivo:** Ingeniería de software precisa, sobria y confiable (*Linear*, *Stripe*, *Raycast*, *GitHub Dark* refinado).

## 1. Identidad de Marca Elegida: Opción B (Identidad Teal `#14B8A6`)
- Logo `T` en `#14B8A6` y `--brand-accent: #14B8A6`, `--brand-hover: #2DD4BF`, `--brand-subtle: rgba(20, 184, 166, 0.12)`, `--on-brand: #041311` (contraste WCAG AA/AAA sobre botones Teal).
- Superficies: `--bg-canvas: #090C10`, `--bg-surface: #10151D`, `--bg-elevated: #161D27`, `--border-subtle: rgba(255, 255, 255, 0.08)`, `--border-strong: rgba(255, 255, 255, 0.16)`.
- Geometría técnica: `--radius-sm: 6px`, `--radius-md: 8px`, `--radius-lg: 10px`.

## 2. Reglas de Ejecución (3 Pasadas)
1. **Pasada 1 (Base & First Fold):** Tokens Teal + unificación logo `T` + Navbar pegado a `top: 0` (sin sangrado al hacer scroll) + Hero limpio (sin `"The Ultimate"`, sin grid 2x2 de botones secundarios, solo 2 CTAs + PowerShell + enlace discreto a GitHub).
2. **Pasada 2 (Producto):** Carrusel sin puntitos macOS (`🔴🟡🟢`), cabecera técnica `36px` + tabs en 1 fila horizontal deslizable en móvil pegada al screenshot + Key Capabilities compacto (2 cols desktop, iconos `18px` inline junto al título).
3. **Pasada 3 (Conversión & Cierre):** Downloads (badge `Recommended` inline + fila compacta de docs/releases), Pricing (colores de tier unificados + badge `Most Popular` inline + fix de icono escudo `18×18` `flex-shrink: 0` en caja de garantía alineada a la izquierda), FAQ en acordeón fino con líneas divisoras y chevron monocromático, Donate unificado en 1 solo panel compacto, Socials en franja compacta monocromática sin caja ámbar.
