# Rounded Rect Outline for Garry's Mod

**Version:** `2.3.0`

`surface.DrawOutlinedRoundedRect` draws rounded rectangle outlines in HUD paint hooks. For VGUI panels, call `self:DrawOutlinedRoundedRect` from `Paint` using panel-local coordinates. Both the outside and inside edges use a soft alpha transition, including the inner edge around the hollow center.

The library is client-side, uses Garry's Mod's built-in Lua APIs, and has no external dependencies.

## Demo

The optional demo shows several corner-radius and stroke-width combinations.
![Demo showcase of rounded rectangle outlines with various radius and thickness combinations](DrawOutlinedRoundedRect.jpg)

To capture the screenshot, install both files, run `danlib_rounded_rect_demo` in the client console, and capture the showcase panel.

## Installation

Copy the library to your addon's client autorun folder:

```text
your_addon/
└── lua/
    └── autorun/
        └── client/
            └── cl_rounded_rect.lua
```

The library's full addon path is `lua/autorun/client/cl_rounded_rect.lua`.

The visual demo is optional. Copy `cl_rounded_rect_demo.lua` into the same folder, after `cl_rounded_rect.lua`, and ensure the library loads first:

```text
your_addon/
└── lua/
    └── autorun/
        └── client/
            ├── cl_rounded_rect.lua
            └── cl_rounded_rect_demo.lua
```

Restart or reload the addon on the client. The library adds `surface.DrawOutlinedRoundedRect` and registers `Panel:DrawOutlinedRoundedRect` on the Panel metatable when the file loads.

## Quick start

For HUD hooks, pass screen-space coordinates:

```lua
hook.Add('HUDPaint', 'MyRoundedOutline', function()
    surface.DrawOutlinedRoundedRect(
        100, 100,      -- x, y
        240, 100,      -- width, height
        24,            -- corner radius
        3,             -- stroke thickness
        color_white
    )
end)
```

Use `surface.DrawOutlinedRoundedRect` in screen-space hooks such as `HUDPaint` or `PostDrawHUD`. In a VGUI panel's `Paint` method, use `self:DrawOutlinedRoundedRect` with panel-local coordinates instead; see the VGUI examples below.

## API

```lua
surface.DrawOutlinedRoundedRect(x, y, w, h, radius, thickness, color)
panel:DrawOutlinedRoundedRect(x, y, w, h, radius, thickness, color)
```

| Parameter | Type | Default | Description |
|---|---|---|---|
| `x`, `y` | number | — | Top-left position; screen coordinates for `surface.*`, panel-local coordinates for `Panel:*` |
| `w`, `h` | number | — | Rectangle width and height |
| `radius` | number | `0` | Corner radius, limited by half the shorter side |
| `thickness` | number | `1` | Stroke width in pixels |
| `color` | Color | `color_white` | Stroke color; `color.a` controls opacity. The Panel mesh path also multiplies it by the alpha of the panel and its ancestors. |

### Parameter rules

- Coordinates, width, height, radius, and thickness are rounded to whole pixels.
- Negative width or height is treated as zero. A zero-sized rectangle draws nothing.
- Radius is clamped to `0..min(floor(w / 2), floor(h / 2))`.
- With a positive radius, thickness is clamped to `0..radius`.
- With radius `0`, the function draws a square-cornered rectangle and clamps thickness to half the shorter side.
- A radius that clamps to `0` uses the square-cornered surface fast path; it does not use the rounded mesh.
- A zero or negative thickness draws nothing.
- The function does not return a value.

The outline's antialiasing fringe can extend up to `0.5` pixels outside the supplied rectangle. Allow for this when drawing close to clipping boundaries.

## Examples

### HUD outline

```lua
hook.Add('HUDPaint', 'StatusCardOutline', function()
    local x, y = 80, 100
    local width, height = 260, 96
    surface.DrawOutlinedRoundedRect(x, y, width, height, 18, 2, Color(125, 138, 205))
end)
```

### Pill-shaped outline

Use half the height as the radius to make a pill:

```lua
hook.Add('HUDPaint', 'PillOutline', function()
    local x, y = 80, 220
    local width, height = 280, 56
    surface.DrawOutlinedRoundedRect(x, y, width, height, height / 2, 3, Color(116, 192, 160))
end)
```

### Outline over a filled panel

Draw the fill first, then draw the outline over it:

```lua
hook.Add('HUDPaint', 'FilledCard', function()
    local x, y = 80, 310
    local width, height = 260, 88
    local radius = 16
    draw.RoundedBox(radius, x, y, width, height, Color(28, 34, 46))
    surface.DrawOutlinedRoundedRect(x, y, width, height, radius, 2, Color(90, 180, 255))
end)
```

### Draw from a VGUI panel

`Panel:Paint` coordinates are local to the panel. Use the Panel method so the mesh origin is converted to screen coordinates:

```lua
local panel = vgui.Create('DPanel')
panel:SetSize(280, 84)
panel:SetPaintBackground(false)
panel.Paint = function(self, width, height)
    self:DrawOutlinedRoundedRect(0, 0, width, height, 18, 2, Color(120, 190, 255))
end
```

The Panel method is registered by the library through `FindMetaTable('Panel')`. For rounded mesh draws, it converts only the outline's origin; width, height, radius, thickness, and mesh geometry remain unchanged. The radius-zero surface fast path keeps panel-local coordinates.

### Fade an outline with its panel

For a rounded mesh outline, `Panel:DrawOutlinedRoundedRect` combines the supplied color alpha with the alpha of the panel and its parent panels. This lets an outline drawn by a child panel fade along with a parent window that is animated with `AlphaTo`:

```lua
local popup = vgui.Create('DPanel')
popup:SetSize(320, 180)
popup:Center()

local card = vgui.Create('DPanel', popup)
card:SetSize(280, 120)
card:Center()
card:SetPaintBackground(false)
card.Paint = function(self, width, height)
    self:DrawOutlinedRoundedRect(0, 0, width, height, 18, 2, Color(120, 190, 255, 220))
end

-- Call this from your close handler:
local function ClosePopup()
    popup:AlphaTo(0, 0.1, 0, function()
        if IsValid(popup) then
            popup:Remove()
        end
    end)
end
```

The outline fades during the same transition as the parent. The input `Color` is not modified. A rounded mesh drawn through `surface.DrawOutlinedRoundedRect` has no panel context, so pass the desired alpha in `color.a` yourself. The function draws only when called; a HUD hook must also stop drawing when its UI closes.

### Inset outline inside a VGUI panel

Panel-local offsets work the same way:

```lua
panel.Paint = function(self, width, height)
    self:DrawOutlinedRoundedRect(8, 8, width - 16, height - 16, 14, 2, Color(120, 190, 255))
end
```

### Square-corner outline in a VGUI panel

The Panel method also handles the radius-zero fast path:

```lua
panel.Paint = function(self, width, height)
    self:DrawOutlinedRoundedRect(0, 0, width, height, 0, 2, color_white)
end
```

### VGUI coordinate and clipping note

Do not pass panel-local `(0, 0)` to `surface.DrawOutlinedRoundedRect` when using the mesh path: direct `surface.*` calls use screen-space mesh coordinates, while VGUI's automatic origin offset applies to surface drawing operations. Use `self:DrawOutlinedRoundedRect(...)` in `Paint` for both rounded and square outlines. The Panel method handles the square fast path without applying the panel offset twice.

The Panel method converts coordinates but does not create an additional clipping region. If the panel is inside a clipped or scrolling parent, verify the outline at the parent's edges. The antialiasing fringe can also extend up to `0.5` pixels beyond the rectangle; inset it slightly near clipping boundaries.

### Compare radius and thickness settings

```lua
local examples = {
    { radius = 8,  thickness = 1, color = Color(125, 138, 205) },
    { radius = 20, thickness = 2, color = Color(116, 192, 160) },
    { radius = 40, thickness = 4, color = Color(240, 180, 90) },
    { radius = 40, thickness = 15, color = Color(235, 110, 130) }
}

hook.Add('HUDPaint', 'OutlineComparison', function()
    for i = 1, #examples do
        local example = examples[i]
        local x = 80 + (i - 1) * 220
        surface.DrawOutlinedRoundedRect(x, 420, 190, 92, example.radius, example.thickness, example.color)
    end
end)
```

The radius is automatically reduced if the rectangle is too small to fit it.

### Translucent outline

The alpha component of the color is combined with the edge fade:

```lua
hook.Add('HUDPaint', 'TranslucentOutline', function()
    surface.DrawOutlinedRoundedRect(380, 100, 240, 80, 18, 3, Color(90, 180, 255, 150))
end)
```

For a rounded mesh drawn through `surface.DrawOutlinedRoundedRect`, the color alpha does not automatically follow a VGUI panel's `SetAlpha` or `AlphaTo` animation. Use `Panel:DrawOutlinedRoundedRect` inside `Paint` when the outline should inherit the panel and ancestor alpha. The radius-zero surface fast path uses regular surface rectangles instead.

## How it works

Rounded outlines are built as a triangle mesh. Each corner has three radial bands: an outer fade, a solid stroke, and an inner fade. Matching horizontal and vertical bands form the straight sections. Vertex alpha is interpolated across the triangles to soften both edges. The panel method uses the same mesh, translates panel-local coordinates to screen coordinates, and multiplies the outline alpha by the alpha of the panel and its ancestors. The rounded mesh path of the screen-space `surface` method has no panel context and uses the alpha supplied in `color`; the radius-zero fast path uses regular surface rectangles.

The library creates its material once when the file loads. It does not create render targets or read/write the stencil buffer. Unit points for quarter-circle arcs are cached by segment count and reused across draw calls. Corner detail adapts from 8 to 96 segments based on the radius, targeting a maximum curve chord error of about 0.25 pixels.

The radius controls the corner geometry; it does not change the requested rectangle's width or height. The edge fringe is intentionally soft and may reach half a pixel outside the given bounds.

## Demo command

With `cl_rounded_rect_demo.lua` installed, run this client console command to show or hide the demo:

```text
danlib_rounded_rect_demo
```

The demo hook is removed when the command is run a second time. The demo file can also be omitted entirely from an addon that does not need the showcase.

## Performance and troubleshooting

- Each visible rounded outline call generates one mesh. The material and unit arc coordinates are cached; the mesh itself is generated for each call.
- Rounded mesh calls with fully transparent colors or bounds fully outside the current viewport return before mesh generation. The square-corner fast path remains a small set of surface rectangles.
- If many unchanged outlines are still expensive after profiling, a bounded `IMesh` cache per fixed UI element may avoid rebuilding the same geometry every frame; it is not enabled by default because changing size, radius, stroke, or color requires cache updates.
- If nothing appears, confirm the library is installed in `lua/autorun/client`, the client has loaded it, and the call runs inside a paint hook. In `Panel:Paint`, call `self:DrawOutlinedRoundedRect`; in screen-space hooks, call `surface.DrawOutlinedRoundedRect`.
- If an outline is displaced in VGUI, check that panel-local coordinates are being passed to `self:DrawOutlinedRoundedRect`, not to the screen-space mesh call.
- If a rounded outline stays opaque while its parent fades with `AlphaTo`, use `self:DrawOutlinedRoundedRect` from `Paint`; a direct `surface.DrawOutlinedRoundedRect` call cannot infer the active panel's alpha.
- If the edge is clipped, inset the rectangle slightly to leave room for the half-pixel antialiasing fringe.
- If an outline is unexpectedly rectangular, check that its radius is greater than zero and that its dimensions are large enough for the requested radius.
- If there is no visible outline, check that thickness is greater than zero and that the color alpha is not zero.

For a screen with many frequently redrawn outlines, profile it in-game and reduce unnecessary draw calls.

---

# Gradient Rounded Rectangles

The gradient functions draw only the border; the center remains transparent. They use the same rounded-rectangle rendering library and require no additional files or dependencies.

Both gradient APIs accept an array of at least two `Color` values. Colors are distributed evenly in the order supplied; explicit stop positions are not required.

## Demo
![Demo](DrawGradientRoundedRect.gif)

## Static gradient outline

### API

```lua
surface.DrawGradientRoundedRect(x, y, w, h, radius, thickness, direction, colors)
panel:DrawGradientRoundedRect(x, y, w, h, radius, thickness, direction, colors)
```

| Parameter | Type | Description |
|---|---|---|
| `x`, `y` | number | Top-left position. Screen-space for `surface.*`; panel-local for `Panel:*`. |
| `w`, `h` | number | Rectangle width and height. |
| `radius` | number | Corner radius. `0` produces a square-cornered outline. |
| `thickness` | number | Border width in pixels. |
| `direction` | number | `0` for left-to-right; `1` for top-to-bottom. Other values use horizontal direction. |
| `colors` | table | Array of at least two `Color` values. Stops are evenly distributed along the selected axis. |

For compatibility with the earlier call format, the `thickness` argument may be omitted and the direction and color array passed directly after `radius`:

```lua
surface.DrawGradientRoundedRect(x, y, w, h, radius, direction, colors)
```

When using this shorter form, the border thickness defaults to `1`.

For example, with four colors the stops are placed at 0%, 33.3%, 66.7%, and 100% of the selected horizontal or vertical axis.

### Horizontal HUD gradient

```lua
hook.Add('HUDPaint', 'ExampleStaticGradient', function()
    surface.DrawGradientRoundedRect(
        100, 100, 300, 64,
        14, 3,
        0, -- left to right
        {
            Color(255, 70, 70),
            Color(255, 190, 60),
            Color(80, 200, 120),
            Color(60, 130, 255)
        }
    )
end)
```

### Vertical HUD gradient

```lua
hook.Add('HUDPaint', 'ExampleVerticalGradient', function()
    surface.DrawGradientRoundedRect(100, 190, 300, 100, 18, 3, 1 --[[ top to bottom ]], {
        Color(80, 180, 255),
        Color(150, 100, 255),
        Color(255, 90, 150)
    })
end)
```

### Static gradient in a VGUI panel

Use the Panel method inside `Paint`. Its coordinates are local to the panel, and the function applies panel and ancestor alpha while respecting ancestor clipping:

```lua
local panel = vgui.Create('DPanel')
panel:SetSize(320, 100)
panel:SetPaintBackground(false)
panel.Paint = function(self, width, height)
    self:DrawGradientRoundedRect(0, 0, width, height, 16, 3, 0, {
        Color(255, 80, 90),
        Color(255, 190, 70),
        Color(90, 190, 255)
    })
end
```

## Animated gradient outline

The animated gradient travels around the entire rounded-rectangle perimeter. It is not a horizontal or vertical sweep. The color sequence is cyclic: after the last color, it blends back into the first color so the animation can loop without a hard seam.

### API

```lua
surface.DrawAnimatedGradientRoundedRect(x, y, w, h, radius, thickness, direction, speed, colors)
panel:DrawAnimatedGradientRoundedRect(x, y, w, h, radius, thickness, direction, speed, colors)
```

| Parameter | Type | Description |
|---|---|---|
| `x`, `y` | number | Top-left position. Screen-space for `surface.*`; panel-local for `Panel:*`. |
| `w`, `h` | number | Rectangle width and height. |
| `radius` | number | Corner radius. `0` produces a square-cornered outline. |
| `thickness` | number | Border width in pixels. |
| `direction` | number | `1` moves clockwise; `-1` moves counter-clockwise. |
| `speed` | number | Animation speed in complete color cycles per second. |
| `colors` | table | Array of at least two `Color` values, distributed cyclically around the perimeter. |

`speed = 0` freezes the animation at its initial phase. Negative speed values are treated as `0`. The phase is driven by `RealTime()`, so animation speed is independent of frame rate.

### Animated HUD gradient

```lua
hook.Add('HUDPaint', 'ExampleAnimatedRoundedGradient', function()
    surface.DrawAnimatedGradientRoundedRect(
        100, 300, 300, 64,
        14, 3,
        1,      -- clockwise; use -1 for counter-clockwise
        0.35,   -- 0.35 complete cycles per second
        {
            Color(255, 70, 70),
            Color(255, 190, 60),
            Color(80, 200, 120),
            Color(60, 130, 255)
        }
    )
end)
```

### Animated gradient in a VGUI panel

```lua
local panel = vgui.Create('DPanel')
panel:SetSize(320, 100)
panel:SetPaintBackground(false)

panel.Paint = function(self, width, height)
    self:DrawAnimatedGradientRoundedRect(
        0, 0, width, height,
        16, 3,
        -1,    -- counter-clockwise
        0.25,  -- cycles per second
        {
            Color(255, 70, 70),
            Color(255, 190, 60),
            Color(80, 200, 120),
            Color(60, 130, 255)
        }
    )
end
```

## Gradient behavior and rendering notes

- Static gradient colors are interpolated in RGB and distributed evenly between adjacent stops. A subtle saturation adjustment is applied between stops; the supplied stop colors themselves remain unchanged.
- Animated gradients use plain cyclic RGB interpolation. The static-gradient saturation adjustment is not applied to the animated API.
- Static `direction` selects the gradient axis: `0` is horizontal and `1` is vertical. Animated `direction` selects movement around the perimeter: `1` is clockwise and `-1` is counter-clockwise. These parameters have different meanings.
- The static and animated functions draw only the outline. They do not fill the rectangle's center.
- The rounded gradient contour uses adaptive arc tessellation with at least 16 segments per quarter-circle and up to 96, with cached unit-arc coordinates. The square-corner variant uses a rectangular contour.
- The outer and inner edges use a soft alpha fringe of up to approximately `0.5` pixels.
- Panel gradient methods use panel-local coordinates, multiply the supplied color alpha by the alpha of the panel and its ancestors, and clip drawing to ancestor panel bounds.
- Call either gradient function from a normal paint/draw callback. The library does not create timers or hooks for you.

## Gradient performance and caching

The static and animated gradient paths use separate caches because their geometry and color update requirements differ.

- Static gradient contour geometry is cached independently of colors. The geometry cache is bounded to 16 entries.
- Interpolated static vertex colors are cached separately, with a bounded cache of 32 entries.
- Repeated static gradients can use persistent local-space `IMesh` objects. Their cache is bounded to 8 entries; least-recently-used meshes are destroyed when evicted. The cache key is independent of screen position, so matching gradients can reuse a mesh when drawn at different positions.
- A newly encountered static appearance is first drawn through the regular mesh path. A persistent `IMesh` is built only when the same geometry/color appearance is requested again, avoiding GPU mesh creation for one-off appearances.
- If persistent mesh creation or model-matrix drawing is unavailable, the static renderer falls back to the regular mesh path.
- Animated gradient geometry is cached separately, with a bounded cache of 24 shapes. Its reusable vertex buffer avoids allocating a new vertex table for every draw.
- Animated vertex colors still need to be updated and submitted as the phase changes. The animated function therefore has per-frame work and is generally more expensive than a repeated static gradient.
- Cache limits are fixed implementation details, not user-facing settings. The caches are bounded to prevent unbounded growth when UI dimensions, colors, or styles change.

For frequently drawn static gradients, reuse the same dimensions, radius, thickness, direction, and colors where possible. For animated gradients, avoid drawing elements that are not currently visible or do not need animation.

## Gradient troubleshooting

- If no gradient appears, check that the library has loaded on the client, the call is made from a paint/draw callback, and `colors` contains at least two valid `Color` values.
- If the gradient runs in the wrong axis, check the static `direction` argument: `0` is horizontal and `1` is vertical.
- If the animation moves in the wrong direction, switch animated `direction` between `1` and `-1`.
- If the animation appears too fast or too slow, adjust `speed`. Values are complete cycles per second; for a restrained effect, try `0.2`–`0.6`.
- If a gradient is displaced in VGUI, use `self:DrawGradientRoundedRect` or `self:DrawAnimatedGradientRoundedRect` inside `Paint` and pass panel-local coordinates.
- If a panel gradient does not fade with its parent, make sure the Panel method is being used rather than the screen-space `surface` method.
- If the outline is clipped at a panel boundary, remember that ancestor clipping is applied and the antialiasing fringe may extend slightly beyond the nominal rectangle.


## License

MIT License.
