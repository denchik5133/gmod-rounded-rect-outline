/***
 *   @addon         DrawOutlinedRoundedRect
 *   @component     UI Rendering
 *   @license       MIT License
 *   @version       2.3.0
 *   @release_date  28/11/2026
 *   @author        DDI Scripts
 *
 *   @contact
 *                  Discord:  https://discord.gg/CND6B5sH3j
 *                  GitHub:   https://github.com/denchik5133/gmod-rounded-rect-outline
 *
 *   @description   Draws antialiased rounded rectangle outlines on the
 *                  client 2D surface, supporting solid colors, static
 *                  multi-color gradients, and animated perimeter gradients.
 *                  Rounded outlines are rendered using triangle meshes with
 *                  per-vertex alpha transitions; no stencil cut is used.
 *
 *   @functions
 *                  - surface.DrawOutlinedRoundedRect: Draws a solid-color
 *                    outline using screen-space coordinates.
 *                  - Panel:DrawOutlinedRoundedRect: Draws a solid-color
 *                    outline using panel-local coordinates inside Paint.
 *
 *                  - surface.DrawGradientRoundedRect: Draws a static
 *                    multi-color gradient outline using screen-space
 *                    coordinates. Supports horizontal and vertical gradients.
 *                  - Panel:DrawGradientRoundedRect: Draws a static gradient
 *                    outline using panel-local coordinates inside Paint.
 *
 *                  - surface.DrawAnimatedGradientRoundedRect: Draws an
 *                    animated multi-color gradient traveling around the
 *                    rounded rectangle perimeter.
 *                  - Panel:DrawAnimatedGradientRoundedRect: Draws an animated
 *                    perimeter gradient using panel-local coordinates.
 *
 *                  - _GetUnitArc (internal): Returns cached unit-circle
 *                    points for a quarter arc at the requested detail.
 *                  - _GetSegmentCount (internal): Selects curve detail
 *                    from the radius and a subpixel error target.
 *                  - _NormalizeRectArguments (internal): Rounds and clamps
 *                    rectangle dimensions and outline parameters.
 *
 *   @example
 *                  -- Solid outline:
 *                  hook.Add('HUDPaint', 'MyRoundedRect', function()
 *                      surface.DrawOutlinedRoundedRect(100, 100, 200, 100, 16, 2, color_white)
 *                  end)
 *
 *                  -- Static horizontal gradient:
 *                  hook.Add('HUDPaint', 'MyGradientRect', function()
 *                      surface.DrawGradientRoundedRect(100, 220, 200, 100, 16, 3, 0, {
 *                          Color(255, 70, 70),
 *                          Color(255, 190, 60),
 *                          Color(60, 130, 255)
 *                      })
 *                  end)
 *
 *                  -- Animated perimeter gradient:
 *                  hook.Add('HUDPaint', 'MyAnimatedGradientRect', function()
 *                      surface.DrawAnimatedGradientRoundedRect(100, 340, 200, 100, 16, 3, 1, 0.35, {
 *                           Color(255, 70, 70),
 *                           Color(255, 190, 60),
 *                           Color(60, 130, 255)
 *                       })
 *                  end)
 *
 *                  -- Panel-local coordinates in a VGUI Paint method:
 *                  panel.Paint = function(self, w, h)
 *                      self:DrawOutlinedRoundedRect(0, 0, w, h, 16, 2, color_white)
 *
 *                      self:DrawGradientRoundedRect(0, 0, w, h, 16, 3, 0, {
 *                           Color(255, 70, 70),
 *                           Color(60, 130, 255)
 *                      })
 *
 *                      self:DrawAnimatedGradientRoundedRect(0, 0, w, h, 16, 3, 1, 0.35, {
 *                           Color(255, 70, 70),
 *                           Color(60, 130, 255)
 *                       })
 *                  end
 *
 *   @notes         Rounded outlines are built from three radial bands at
 *                  each corner (outer fade, solid stroke, inner fade) and
 *                  matching horizontal/vertical bands along straight edges.
 *                  Vertex alpha is interpolated across mesh triangles,
 *                  smoothing both contours without a stencil cut.
 *
 *                  Static gradients interpolate multiple Color stops evenly
 *                  across the selected axis:
 *                  direction 0 = horizontal (left to right),
 *                  direction 1 = vertical (top to bottom).
 *
 *                  Animated gradients interpolate colors cyclically around
 *                  the entire outline perimeter:
 *                  direction 1 = clockwise,
 *                  direction -1 = counter-clockwise.
 *                  Speed is measured in complete color cycles per second.
 *                  A speed of 0 freezes the animation.
 *
 *                  Gradient functions draw only the outline; the center
 *                  remains transparent. At least two Color values are
 *                  required in the colors table.
 *
 *                  The Panel methods are registered through
 *                  FindMetaTable('Panel'). They use panel-local coordinates
 *                  and apply the alpha of the panel and its ancestors.
 *                  Panel gradient rendering also respects ancestor clipping.
 *
 *                  The original Panel method converts the origin to screen
 *                  coordinates for the rounded mesh path; width, height,
 *                  radius, thickness, and mesh geometry remain unchanged.
 *                  When the effective radius is zero, it keeps panel-local
 *                  coordinates so the surface fast path is offset only once.
 *
 *                  Outlines inside DanLib scroll canvases are clipped to
 *                  their scroll viewport without changing other panel
 *                  drawing paths.
 *
 *                  Quarter-circle coordinates are cached by segment count
 *                  (8-96 segments) and selected to keep chord error near
 *                  0.25 pixels. Transparent and fully off-screen mesh draws
 *                  return early. The material is created once when this
 *                  file loads; no render targets or stencil buffer are used.
 *
 *                  Gradient rendering uses bounded geometry, color, and mesh
 *                  caches to reduce repeated work. Animated gradients reuse
 *                  cached geometry and vertex buffers, while updating vertex
 *                  colors as the animation phase changes.
 *
 *                  The antialiasing ramp can extend up to 0.5 pixels beyond
 *                  the supplied rectangle. When the panel is inside a DanLib
 *                  scroll canvas, the Panel method clips that mesh to the
 *                  scroll viewport; direct surface calls are unchanged.
 */



local _cos = math.cos
local _sin = math.sin
local _rad = math.rad
local _min = math.min
local _abs = math.abs
local _max = math.max
local _ipairs = ipairs
local _pairs = pairs
local _tableConcat = table.concat
local _type = type
local _pcall = pcall
local _floor = math.floor
local _ceil = math.ceil
local _acos = math.acos
local _Round = math.Round
local _atan2 = math.atan2
local _pi = math.pi
local _ScrW = ScrW
local _ScrH = ScrH

local _MeshBegin = mesh.Begin
local _MeshEnd = mesh.End
local _MeshPosition = mesh.Position
local _MeshColor = mesh.Color
local _MeshAdvanceVertex = mesh.AdvanceVertex
local _MeshCreate = Mesh
local _Vector = Vector
local _RenderSetMaterial = render.SetMaterial
local _SetScissorRect = render.SetScissorRect
local _SetDrawColor = surface.SetDrawColor
local _DrawRect = surface.DrawRect
local _IsValid = IsValid
local _Color = Color
local _RealTime = RealTime
local _tonumber = tonumber
local _tostring = tostring
local _CreateMaterial = CreateMaterial
local _Matrix = Matrix
local _CamPushModelMatrix = cam.PushModelMatrix
local _CamPopModelMatrix = cam.PopModelMatrix

local MIN_SEGMENTS = 8
local GRADIENT_MIN_SEGMENTS = 16
local MAX_SEGMENTS = 96
local MAX_CURVE_ERROR = 0.25
local MAX_EDGE_FADE = 0.5
local GRADIENT_SATURATION_BOOST = 0.12

local ARC_CACHE = { }
local TAB = { }
local LEN = 0

local function _GetUnitArc(segments)
    local arc = ARC_CACHE[segments]
    if (arc) then
        return arc
    end

    arc = { }
    local angleStep = _pi * 0.5 / segments

    for i = 0, segments do
        local angle = i * angleStep
        arc[i + 1] = {
            x = _cos(angle),
            y = _sin(angle)
        }
    end

    ARC_CACHE[segments] = arc
    return arc
end

-- Additional stuff to scissor rect. needed for panels, i.e. multiple DScrollPanels clipping.
local function _PushScissorRect(x, y, endX, endY)
    local prev = TAB[LEN]
    if prev then
        x = _max(prev[1], x)
        y = _max(prev[2], y)
        endX = _min(prev[3], endX)
        endY = _min(prev[4], endY)
    end

    LEN = LEN + 1
    TAB[LEN] = { x, y, endX, endY }
    _SetScissorRect(x, y, endX, endY, true)
end

-- Pops last scissor rect's boundaries from the stack.
local function _PopScissorRect()
    TAB[LEN] = nil
    LEN = _max(0, LEN - 1)

    local newTab = TAB[LEN]
    if newTab then
        _SetScissorRect(newTab[1], newTab[2], newTab[3], newTab[4], true)
    else
        _SetScissorRect(0, 0, 0, 0, false)
    end
end

-- Choose enough straight segments per quarter-circle to keep the maximum
-- chord deviation below MAX_CURVE_ERROR pixels, within safe quality bounds.
local function _GetSegmentCount(radius)
    local curveRadius = radius + MAX_EDGE_FADE
    local maxHalfStep = _acos(1 - MAX_CURVE_ERROR / curveRadius)
    local segments = _ceil((_pi * 0.25) / maxHalfStep)
    return _min(MAX_SEGMENTS, _max(MIN_SEGMENTS, segments))
end

-- Gradient contours use the same adaptive chord-error calculation and cached
-- unit arcs as the regular outline, with a higher minimum detail.
local function _GetGradientSegmentCount(radius)
    local curveRadius = radius + MAX_EDGE_FADE
    local maxHalfStep = _acos(1 - MAX_CURVE_ERROR / curveRadius)
    local segments = _ceil((_pi * 0.25) / maxHalfStep)
    return _min(MAX_SEGMENTS, _max(GRADIENT_MIN_SEGMENTS, segments))
end

local function _NormalizeRectArguments(x, y, w, h, radius, thickness, color)
    x = _Round(x)
    y = _Round(y)
    w = _max(_Round(w), 0)
    h = _max(_Round(h), 0)
    radius = _min(_max(_Round(radius or 0), 0), _floor(w * 0.5), _floor(h * 0.5))
    thickness = _min(_max(_Round(thickness or 1), 0), radius > 0 and radius or _floor(_min(w, h) * 0.5))
    return x, y, w, h, radius, thickness, color or color_white
end

local function _DrawPlainOutline(x, y, w, h, thickness, color)
    if (thickness <= 0 or w <= 0 or h <= 0) then
        return
    end

    _SetDrawColor(color)
    _DrawRect(x, y, w, thickness)
    _DrawRect(x, y + h - thickness, w, thickness)

    local sideHeight = h - thickness * 2
    if (sideHeight > 0) then
        _DrawRect(x, y + thickness, thickness, sideHeight)
        _DrawRect(x + w - thickness, y + thickness, thickness, sideHeight)
    end
end

local OUTLINE_MATERIAL = CreateMaterial('DDI_RoundedRectAA_VertexAlpha', 'UnlitGeneric', {
    ['$basetexture'] = 'color/white',
    ['$translucent'] = '1',
    ['$vertexalpha'] = '1',
    ['$vertexcolor'] = '1',
    ['$nocull'] = '1'
})

-- All mesh vertices use alpha 0 or 1; raster interpolation creates the edge
-- fade, so no per-vertex alpha multiplication or rounding is necessary.
local function _EmitVertex(x, y, color, alpha)
    _MeshPosition(x, y, 0)
    _MeshColor(color.r, color.g, color.b, alpha == 0 and 0 or (color.a or 255))
    _MeshAdvanceVertex()
end

local function _EmitQuad(x1, y1, a1, x2, y2, a2, x3, y3, a3, x4, y4, a4, color)
    _EmitVertex(x1, y1, color, a1)
    _EmitVertex(x2, y2, color, a2)
    _EmitVertex(x3, y3, color, a3)

    _EmitVertex(x1, y1, color, a1)
    _EmitVertex(x3, y3, color, a3)
    _EmitVertex(x4, y4, color, a4)
end

local function _EmitRoundedCorner(cx, cy, outerRadius, outerFullRadius, innerFullRadius, innerZeroRadius, startAngle, segments, color)
    local arc = _GetUnitArc(segments)
    local startRadians = _rad(startAngle)
    local startCos = _cos(startRadians)
    local startSin = _sin(startRadians)

    for i = 1, segments do
        local unit1 = arc[i]
        local unit2 = arc[i + 1]
        local cos1 = unit1.x * startCos - unit1.y * startSin
        local sin1 = unit1.x * startSin + unit1.y * startCos
        local cos2 = unit2.x * startCos - unit2.y * startSin
        local sin2 = unit2.x * startSin + unit2.y * startCos

        local outerX1 = cx + cos1 * outerRadius
        local outerY1 = cy + sin1 * outerRadius
        local outerX2 = cx + cos2 * outerRadius
        local outerY2 = cy + sin2 * outerRadius
        local outerFullX1 = cx + cos1 * outerFullRadius
        local outerFullY1 = cy + sin1 * outerFullRadius
        local outerFullX2 = cx + cos2 * outerFullRadius
        local outerFullY2 = cy + sin2 * outerFullRadius
        local innerFullX1 = cx + cos1 * innerFullRadius
        local innerFullY1 = cy + sin1 * innerFullRadius
        local innerFullX2 = cx + cos2 * innerFullRadius
        local innerFullY2 = cy + sin2 * innerFullRadius
        local innerZeroX1 = cx + cos1 * innerZeroRadius
        local innerZeroY1 = cy + sin1 * innerZeroRadius
        local innerZeroX2 = cx + cos2 * innerZeroRadius
        local innerZeroY2 = cy + sin2 * innerZeroRadius

        _EmitQuad(outerX1, outerY1, 0, outerX2, outerY2, 0, outerFullX2, outerFullY2, 1, outerFullX1, outerFullY1, 1, color)
        _EmitQuad(outerFullX1, outerFullY1, 1, outerFullX2, outerFullY2, 1, innerFullX2, innerFullY2, 1, innerFullX1, innerFullY1, 1, color)
        _EmitQuad(innerFullX1, innerFullY1, 1, innerFullX2, innerFullY2, 1, innerZeroX2, innerZeroY2, 0, innerZeroX1, innerZeroY1, 0, color)
    end
end

local function _EmitHorizontalBand(x1, x2, y1, alpha1, y2, alpha2, color)
    _EmitQuad(x1, y1, alpha1, x2, y1, alpha1, x2, y2, alpha2, x1, y2, alpha2, color)
end

local function _EmitVerticalBand(y1, y2, x1, alpha1, x2, alpha2, color)
    _EmitQuad(x1, y1, alpha1, x2, y1, alpha2, x2, y2, alpha2, x1, y2, alpha1, color)
end

--- surface.DrawOutlinedRoundedRect(x, y, w, h, radius, thickness, color)
function surface.DrawOutlinedRoundedRect(x, y, w, h, radius, thickness, color)
    x, y, w, h, radius, thickness, color = _NormalizeRectArguments(x, y, w, h, radius, thickness, color)

    if (thickness <= 0 or w <= 0 or h <= 0 or (color.a or 255) <= 0) then
        return
    end

    if (radius <= 0) then
        _DrawPlainOutline(x, y, w, h, thickness, color)
        return
    end

    local viewportWidth = _ScrW()
    local viewportHeight = _ScrH()
    if (x + w + MAX_EDGE_FADE <= 0 or y + h + MAX_EDGE_FADE <= 0 or x - MAX_EDGE_FADE >= viewportWidth or y - MAX_EDGE_FADE >= viewportHeight) then
        return
    end

    local edgeFade = _min(0.5, thickness * 0.5)
    local innerRadius = _max(radius - thickness, 0)
    local outerFullRadius = radius - edgeFade
    local innerFullRadius = innerRadius + edgeFade
    local innerZeroRadius = _max(innerRadius - edgeFade, 0)
    local segments = _GetSegmentCount(radius)
    local triangleCount = segments * 24 + 24

    _RenderSetMaterial(OUTLINE_MATERIAL)
    _MeshBegin(MATERIAL_TRIANGLES, triangleCount)

    _EmitHorizontalBand(x + radius, x + w - radius, y - edgeFade, 0, y + edgeFade, 1, color)
    _EmitHorizontalBand(x + radius, x + w - radius, y + edgeFade, 1, y + thickness - edgeFade, 1, color)
    _EmitHorizontalBand(x + radius, x + w - radius, y + thickness - edgeFade, 1, y + thickness + edgeFade, 0, color)

    _EmitHorizontalBand(x + radius, x + w - radius, y + h - thickness - edgeFade, 0, y + h - thickness + edgeFade, 1, color)
    _EmitHorizontalBand(x + radius, x + w - radius, y + h - thickness + edgeFade, 1, y + h - edgeFade, 1, color)
    _EmitHorizontalBand(x + radius, x + w - radius, y + h - edgeFade, 1, y + h + edgeFade, 0, color)

    _EmitVerticalBand(y + radius, y + h - radius, x - edgeFade, 0, x + edgeFade, 1, color)
    _EmitVerticalBand(y + radius, y + h - radius, x + edgeFade, 1, x + thickness - edgeFade, 1, color)
    _EmitVerticalBand(y + radius, y + h - radius, x + thickness - edgeFade, 1, x + thickness + edgeFade, 0, color)

    _EmitVerticalBand(y + radius, y + h - radius, x + w - thickness - edgeFade, 0, x + w - thickness + edgeFade, 1, color)
    _EmitVerticalBand(y + radius, y + h - radius, x + w - thickness + edgeFade, 1, x + w - edgeFade, 1, color)
    _EmitVerticalBand(y + radius, y + h - radius, x + w - edgeFade, 1, x + w + edgeFade, 0, color)

    _EmitRoundedCorner(x + radius, y + radius, radius + edgeFade, outerFullRadius, innerFullRadius, innerZeroRadius, 180, segments, color)
    _EmitRoundedCorner(x + w - radius, y + radius, radius + edgeFade, outerFullRadius, innerFullRadius, innerZeroRadius, 270, segments, color)
    _EmitRoundedCorner(x + w - radius, y + h - radius, radius + edgeFade, outerFullRadius, innerFullRadius, innerZeroRadius, 0, segments, color)
    _EmitRoundedCorner(x + radius, y + h - radius, radius + edgeFade, outerFullRadius, innerFullRadius, innerZeroRadius, 90, segments, color)

    _MeshEnd()
end

local FILL_MATERIAL = _CreateMaterial('DDI_RoundedRectFill_VertexAlpha', 'UnlitGeneric', {
    ['$basetexture'] = 'color/white',
    ['$translucent'] = '1',
    ['$vertexalpha'] = '1',
    ['$vertexcolor'] = '1',
    ['$nocull'] = '1'
})

local function _PrepareGradientColors(colors, alphaMultiplier)
    if (_type(colors) ~= 'table') then
        return
    end

    local prepared = { }
    local count = 0
    alphaMultiplier = alphaMultiplier or 1

    for _, color in _ipairs(colors) do
        if (_type(color) ~= 'table' or _type(color.r) ~= 'number' or _type(color.g) ~= 'number' or _type(color.b) ~= 'number') then
            return
        end

        count = count + 1
        prepared[count] = {
            r = color.r,
            g = color.g,
            b = color.b,
            a = (color.a or 255) * alphaMultiplier
        }
    end

    if (count < 2) then
        return
    end

    return prepared
end

-- Static gradient interpolation with a lightweight RGB saturation adjustment.
-- The adjustment is zero at both ends of each color segment.
local function _GetGradientChannels(colors, t)
    local count = #colors
    t = _max(0, _min(t, 1))

    local position = t * (count - 1)
    local index = _min(_floor(position) + 1, count - 1)
    local fraction = position - (index - 1)
    local inverse = 1 - fraction
    local first = colors[index]
    local second = colors[index + 1]

    local r = first.r * inverse + second.r * fraction
    local g = first.g * inverse + second.g * fraction
    local b = first.b * inverse + second.b * fraction
    local a = first.a * inverse + second.a * fraction

    local strength = GRADIENT_SATURATION_BOOST * 4 * fraction * (1 - fraction)

    if (strength > 0) then
        local maximum = _max(r, _max(g, b))
        if (maximum > 0) then
            local factor = 1 + strength
            r = _max(0, maximum - (maximum - r) * factor)
            g = _max(0, maximum - (maximum - g) * factor)
            b = _max(0, maximum - (maximum - b) * factor)
        end
    end

    return _Round(r), _Round(g), _Round(b), _Round(a)
end

local function _GetGradientT(x, y, left, top, width, height, direction)
    if (direction == 1) then
        return (y - top) / height
    end
    return (x - left) / width
end

local function _ClipGradientPolygon(polygon, boundary, direction, keepGreater)
    local clipped = { }
    local count = #polygon
    if (count == 0) then
        return clipped
    end

    local function getAxis(vertex)
        return (direction == 1) and vertex.y or vertex.x
    end

    local previous = polygon[count]
    local previousAxis = getAxis(previous)
    local previousInside = keepGreater and previousAxis >= boundary or (not keepGreater and previousAxis <= boundary)

    for i = 1, count do
        local current = polygon[i]
        local currentAxis = getAxis(current)
        local currentInside = keepGreater and currentAxis >= boundary or (not keepGreater and currentAxis <= boundary)

        if (currentInside ~= previousInside) then
            local denominator = currentAxis - previousAxis
            local fraction = (denominator == 0) and 0 or ((boundary - previousAxis) / denominator)
            clipped[#clipped + 1] = {
                x = previous.x + (current.x - previous.x) * fraction,
                y = previous.y + (current.y - previous.y) * fraction,
                alpha = previous.alpha + (current.alpha - previous.alpha) * fraction
            }
        end

        if (currentInside) then
            clipped[#clipped + 1] = current
        end

        previous = current
        previousAxis = currentAxis
        previousInside = currentInside
    end

    return clipped
end

local _BuildRoundedContour

-- Geometry is cached independently of colors. Each cached vertex stores only
-- local position, gradient coordinate and edge alpha (4 numbers per vertex).
local function _AppendGradientVertex(vertices, vertex, left, top, width, height, direction)
    vertices[#vertices + 1] = vertex.x
    vertices[#vertices + 1] = vertex.y
    vertices[#vertices + 1] = _GetGradientT(vertex.x, vertex.y, left, top, width, height, direction)
    vertices[#vertices + 1] = vertex.alpha
end

local function _AppendGradientTriangle(vertices, first, second, third, colorCount, left, top, width, height, direction)
    local axisOrigin = (direction == 1) and top or left
    local axisLength = (direction == 1) and height or width

    for stopIndex = 1, colorCount - 1 do
        local lowerT = (stopIndex - 1) / (colorCount - 1)
        local upperT = stopIndex / (colorCount - 1)
        local polygon = {
            { x = first.x, y = first.y, alpha = first.alpha },
            { x = second.x, y = second.y, alpha = second.alpha },
            { x = third.x, y = third.y, alpha = third.alpha }
        }

        polygon = _ClipGradientPolygon(polygon, axisOrigin + lowerT * axisLength, direction, true)
        polygon = _ClipGradientPolygon(polygon, axisOrigin + upperT * axisLength, direction, false)

        for i = 2, #polygon - 1 do
            local a = polygon[1]
            local b = polygon[i]
            local c = polygon[i + 1]
            local area = (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)

            if (_abs(area) > 0.00001) then
                _AppendGradientVertex(vertices, a, left, top, width, height, direction)
                _AppendGradientVertex(vertices, b, left, top, width, height, direction)
                _AppendGradientVertex(vertices, c, left, top, width, height, direction)
            end
        end
    end
end

local GRADIENT_GEOMETRY_CACHE = { }
local GRADIENT_GEOMETRY_CACHE_SIZE = 16
local GRADIENT_GEOMETRY_CLOCK = 0
local GRADIENT_VERTEX_BUFFER = { }
local GRADIENT_VERTEX_BUFFER_LENGTH = 0
local GRADIENT_COLOR_CACHE = { }
local GRADIENT_COLOR_CACHE_SIZE = 32
local GRADIENT_COLOR_CACHE_CLOCK = 0

-- Persistent IMesh objects for static gradients. Mesh vertices stay in local
-- coordinates; a model matrix supplies the screen position at draw time.
local GRADIENT_MESH_CACHE = { }
local GRADIENT_MESH_CACHE_SIZE = 8
local GRADIENT_MESH_CACHE_CLOCK = 0
local GRADIENT_MESH_SEEN_CACHE = { }
local GRADIENT_MESH_SEEN_CACHE_SIZE = 32
local GRADIENT_MESH_SEEN_CLOCK = 0
local GRADIENT_DRAW_MATRIX = _Matrix and _Matrix() or nil

local function _BuildGradientGeometry(width, height, radius, thickness, direction, colorCount)
    local geometry = { }

    if (radius <= 0) then
        local outer = {
            { x = 0, y = 0 }, { x = width, y = 0 },
            { x = width, y = height }, { x = 0, y = height }
        }
        local inner = {
            { x = thickness, y = thickness },
            { x = width - thickness, y = thickness },
            { x = width - thickness, y = height - thickness },
            { x = thickness, y = height - thickness }
        }

        for i = 1, 4 do
            local nextIndex = (i == 4) and 1 or (i + 1)
            local a, b = outer[i], outer[nextIndex]
            local c, d = inner[nextIndex], inner[i]
            _AppendGradientTriangle(geometry, { x = a.x, y = a.y, alpha = 1 }, { x = b.x, y = b.y, alpha = 1 }, { x = c.x, y = c.y, alpha = 1 }, colorCount, 0, 0, width, height, direction)
            _AppendGradientTriangle(geometry, { x = a.x, y = a.y, alpha = 1 }, { x = c.x, y = c.y, alpha = 1 }, { x = d.x, y = d.y, alpha = 1 }, colorCount, 0, 0, width, height, direction)
        end
        return geometry
    end

    local segments = _GetGradientSegmentCount(radius)
    local outerFade = _BuildRoundedContour(0, 0, width, height, radius, segments, MAX_EDGE_FADE)
    local outerEdge = _BuildRoundedContour(0, 0, width, height, radius, segments, 0)
    local innerEdge = _BuildRoundedContour(0, 0, width, height, radius, segments, -thickness)
    local innerFade = _BuildRoundedContour(0, 0, width, height, radius, segments, -(thickness + MAX_EDGE_FADE))
    local pointCount = #outerEdge

    for i = 1, pointCount do
        local nextIndex = (i == pointCount) and 1 or (i + 1)
        local a, b = outerFade[i], outerFade[nextIndex]
        local c, d = outerEdge[nextIndex], outerEdge[i]
        _AppendGradientTriangle(geometry, { x = a.x, y = a.y, alpha = 0 }, { x = b.x, y = b.y, alpha = 0 }, { x = c.x, y = c.y, alpha = 1 }, colorCount, 0, 0, width, height, direction)
        _AppendGradientTriangle(geometry, { x = a.x, y = a.y, alpha = 0 }, { x = c.x, y = c.y, alpha = 1 }, { x = d.x, y = d.y, alpha = 1 }, colorCount, 0, 0, width, height, direction)

        a, b = outerEdge[i], outerEdge[nextIndex]
        c, d = innerEdge[nextIndex], innerEdge[i]
        _AppendGradientTriangle(geometry, { x = a.x, y = a.y, alpha = 1 }, { x = b.x, y = b.y, alpha = 1 }, { x = c.x, y = c.y, alpha = 1 }, colorCount, 0, 0, width, height, direction)
        _AppendGradientTriangle(geometry, { x = a.x, y = a.y, alpha = 1 }, { x = c.x, y = c.y, alpha = 1 }, { x = d.x, y = d.y, alpha = 1 }, colorCount, 0, 0, width, height, direction)

        a, b = innerEdge[i], innerEdge[nextIndex]
        c, d = innerFade[nextIndex], innerFade[i]
        _AppendGradientTriangle(geometry, { x = a.x, y = a.y, alpha = 1 }, { x = b.x, y = b.y, alpha = 1 }, { x = c.x, y = c.y, alpha = 0 }, colorCount, 0, 0, width, height, direction)
        _AppendGradientTriangle(geometry, { x = a.x, y = a.y, alpha = 1 }, { x = c.x, y = c.y, alpha = 0 }, { x = d.x, y = d.y, alpha = 0 }, colorCount, 0, 0, width, height, direction)
    end

    return geometry
end

local function _GetGradientGeometry(width, height, radius, thickness, direction, colorCount)
    local key = width .. ':' .. height .. ':' .. radius .. ':' .. thickness .. ':' .. direction .. ':' .. colorCount
    GRADIENT_GEOMETRY_CLOCK = GRADIENT_GEOMETRY_CLOCK + 1

    local cached = GRADIENT_GEOMETRY_CACHE[key]
    if (cached) then
        cached.used = GRADIENT_GEOMETRY_CLOCK
        return cached.vertices
    end

    local geometry = _BuildGradientGeometry(width, height, radius, thickness, direction, colorCount)
    local count = 0
    local oldestKey, oldestUse
    for cacheKey, entry in _pairs(GRADIENT_GEOMETRY_CACHE) do
        count = count + 1
        if (not oldestUse or entry.used < oldestUse) then
            oldestKey, oldestUse = cacheKey, entry.used
        end
    end

    if (count >= GRADIENT_GEOMETRY_CACHE_SIZE and oldestKey) then
        GRADIENT_GEOMETRY_CACHE[oldestKey] = nil
    end

    GRADIENT_GEOMETRY_CACHE[key] = {
        vertices = geometry,
        used = GRADIENT_GEOMETRY_CLOCK
    }
    return geometry
end

-- Build a stable signature for the prepared stop colors. Color channels only
-- need to be interpolated when the stop colors (or saturation setting) change.
local function _GetGradientColorSignature(colors, geometryLength, geometryKey)
    local parts = { geometryKey, _tostring(geometryLength), _tostring(GRADIENT_SATURATION_BOOST) }
    for i = 1, #colors do
        local color = colors[i]
        parts[#parts + 1] = _tostring(color.r)
        parts[#parts + 1] = _tostring(color.g)
        parts[#parts + 1] = _tostring(color.b)
        parts[#parts + 1] = _tostring(color.a)
    end
    return _tableConcat(parts, ':')
end

local function _GetGradientColorData(geometry, colors, geometryKey)
    local signature = _GetGradientColorSignature(colors, #geometry, geometryKey)
    GRADIENT_COLOR_CACHE_CLOCK = GRADIENT_COLOR_CACHE_CLOCK + 1

    local cached = GRADIENT_COLOR_CACHE[signature]
    if cached then
        cached.used = GRADIENT_COLOR_CACHE_CLOCK
        return cached.values
    end

    local values = { }
    local outputIndex = 1

    for i = 1, #geometry, 4 do
        local r, g, b, a = _GetGradientChannels(colors, geometry[i + 2])
        values[outputIndex] = r
        values[outputIndex + 1] = g
        values[outputIndex + 2] = b
        values[outputIndex + 3] = _Round(a * geometry[i + 3])
        outputIndex = outputIndex + 4
    end

    local count = 0
    local oldestKey, oldestUse
    for cacheKey, entry in _pairs(GRADIENT_COLOR_CACHE) do
        count = count + 1
        if (not oldestUse or entry.used < oldestUse) then
            oldestKey, oldestUse = cacheKey, entry.used
        end
    end

    if (count >= GRADIENT_COLOR_CACHE_SIZE and oldestKey) then
        GRADIENT_COLOR_CACHE[oldestKey] = nil
    end

    GRADIENT_COLOR_CACHE[signature] = {
        values = values,
        used = GRADIENT_COLOR_CACHE_CLOCK
    }

    return values
end

local function _BuildGradientVertexBuffer(geometry, geometryKey, x, y, colors)
    local vertices = GRADIENT_VERTEX_BUFFER
    local colorData = _GetGradientColorData(geometry, colors, geometryKey)
    local outputIndex = 1
    local colorIndex = 1

    for i = 1, #geometry, 4 do
        vertices[outputIndex] = x + geometry[i]
        vertices[outputIndex + 1] = y + geometry[i + 1]
        vertices[outputIndex + 2] = colorData[colorIndex]
        vertices[outputIndex + 3] = colorData[colorIndex + 1]
        vertices[outputIndex + 4] = colorData[colorIndex + 2]
        vertices[outputIndex + 5] = colorData[colorIndex + 3]
        outputIndex = outputIndex + 6
        colorIndex = colorIndex + 4
    end

    for i = outputIndex, GRADIENT_VERTEX_BUFFER_LENGTH do
        vertices[i] = nil
    end
    GRADIENT_VERTEX_BUFFER_LENGTH = outputIndex - 1
    return vertices
end

local function _DrawGradientMesh(vertices)
    local triangleCount = #vertices / 18
    if (triangleCount <= 0) then
        return
    end

    _RenderSetMaterial(FILL_MATERIAL)
    _MeshBegin(MATERIAL_TRIANGLES, triangleCount)

    for i = 1, #vertices, 6 do
        _MeshPosition(vertices[i], vertices[i + 1], 0)
        _MeshColor(vertices[i + 2], vertices[i + 3], vertices[i + 4], vertices[i + 5])
        _MeshAdvanceVertex()
    end

    _MeshEnd()
end

local function _DestroyGradientMesh(entry)
    if (entry and entry.mesh and entry.mesh.Destroy) then
        entry.mesh:Destroy()
    end
end

-- Draw a local-space IMesh at an arbitrary screen position. The same GPU mesh
-- can therefore be reused by panels that move or share identical appearance.
local function _DrawGradientIMesh(persistentMesh, x, y)
    if (not GRADIENT_DRAW_MATRIX or not _CamPushModelMatrix or not _CamPopModelMatrix) then
        return false
    end

    GRADIENT_DRAW_MATRIX:SetTranslation(_Vector(x, y, 0))
    _CamPushModelMatrix(GRADIENT_DRAW_MATRIX, true)
    _RenderSetMaterial(FILL_MATERIAL)
    persistentMesh:Draw()
    _CamPopModelMatrix()
    return true
end

-- Build or reuse a persistent local-space IMesh for a static gradient.
-- Screen position is intentionally excluded from the cache key.
local function _DrawCachedGradientMesh(x, y, geometry, geometryKey, colors)
    if (not _MeshCreate or not _Vector or not _Matrix or not _CamPushModelMatrix or not _CamPopModelMatrix) then
        local vertices = _BuildGradientVertexBuffer(geometry, geometryKey, x, y, colors)
        _DrawGradientMesh(vertices)
        return
    end

    local colorSignature = _GetGradientColorSignature(colors, #geometry, geometryKey)
    local cacheKey = colorSignature

    GRADIENT_MESH_CACHE_CLOCK = GRADIENT_MESH_CACHE_CLOCK + 1
    local cached = GRADIENT_MESH_CACHE[cacheKey]
    if cached then
        cached.used = GRADIENT_MESH_CACHE_CLOCK
        if (not _DrawGradientIMesh(cached.mesh, x, y)) then
            local vertices = _BuildGradientVertexBuffer(geometry, geometryKey, x, y, colors)
            _DrawGradientMesh(vertices)
        end
        return
    end

    -- Avoid GPU mesh creation for one-off appearances. The same shape/color
    -- combination must be requested twice, regardless of its screen position.
    GRADIENT_MESH_SEEN_CLOCK = GRADIENT_MESH_SEEN_CLOCK + 1
    local seen = GRADIENT_MESH_SEEN_CACHE[cacheKey]
    local seenCount = seen and (seen.count + 1) or 1
    GRADIENT_MESH_SEEN_CACHE[cacheKey] = {
        count = seenCount,
        used = GRADIENT_MESH_SEEN_CLOCK
    }

    if (not seen) then
        local seenEntries = 0
        local oldestSeenKey, oldestSeenUse
        for key, entry in _pairs(GRADIENT_MESH_SEEN_CACHE) do
            seenEntries = seenEntries + 1
            if (not oldestSeenUse or entry.used < oldestSeenUse) then
                oldestSeenKey, oldestSeenUse = key, entry.used
            end
        end

        if (seenEntries > GRADIENT_MESH_SEEN_CACHE_SIZE and oldestSeenKey) then
            GRADIENT_MESH_SEEN_CACHE[oldestSeenKey] = nil
        end
    end

    if (seenCount < 2) then
        local vertices = _BuildGradientVertexBuffer(geometry, geometryKey, x, y, colors)
        _DrawGradientMesh(vertices)
        return
    end

    -- Build vertices at (0, 0): the model matrix applies x/y on every draw.
    local vertices = _BuildGradientVertexBuffer(geometry, geometryKey, 0, 0, colors)
    local triangles = { }

    for i = 1, #vertices, 6 do
        triangles[#triangles + 1] = {
            pos = _Vector(vertices[i], vertices[i + 1], 0),
            normal = _Vector(0, 0, 1),
            color = _Color(vertices[i + 2], vertices[i + 3], vertices[i + 4], vertices[i + 5]),
            u = 0,
            v = 0
        }
    end

    local persistentMesh = _MeshCreate()
    local built = false

    if (persistentMesh and persistentMesh.BuildFromTriangles) then
        built = _pcall(persistentMesh.BuildFromTriangles, persistentMesh, triangles)
    end

    if (not built) then
        _DestroyGradientMesh({ mesh = persistentMesh })
        vertices = _BuildGradientVertexBuffer(geometry, geometryKey, x, y, colors)
        _DrawGradientMesh(vertices)
        return
    end

    local count = 0
    local oldestKey, oldestUse
    for key, entry in _pairs(GRADIENT_MESH_CACHE) do
        count = count + 1
        if (not oldestUse or entry.used < oldestUse) then
            oldestKey, oldestUse = key, entry.used
        end
    end

    if (count >= GRADIENT_MESH_CACHE_SIZE and oldestKey) then
        _DestroyGradientMesh(GRADIENT_MESH_CACHE[oldestKey])
        GRADIENT_MESH_CACHE[oldestKey] = nil
    end

    GRADIENT_MESH_CACHE[cacheKey] = {
        mesh = persistentMesh,
        used = GRADIENT_MESH_CACHE_CLOCK
    }

    if (not _DrawGradientIMesh(persistentMesh, x, y)) then
        vertices = _BuildGradientVertexBuffer(geometry, geometryKey, x, y, colors)
        _DrawGradientMesh(vertices)
    end
end

_BuildRoundedContour = function(x, y, w, h, radius, segments, outerOffset)
    local points = { }
    local outerRadius = radius + outerOffset
    local arc = _GetUnitArc(segments)
    local corners = {
        { x = x + w - radius, y = y + radius, mode = 1 },
        { x = x + w - radius, y = y + h - radius, mode = 2 },
        { x = x + radius, y = y + h - radius, mode = 3 },
        { x = x + radius, y = y + radius, mode = 4 }
    }

    for cornerIndex, corner in _ipairs(corners) do
        for i = 0, segments do
            local unit = arc[i + 1]
            local px, py

            if (corner.mode == 1) then
                px = corner.x + unit.y * outerRadius
                py = corner.y - unit.x * outerRadius
            elseif (corner.mode == 2) then
                px = corner.x + unit.x * outerRadius
                py = corner.y + unit.y * outerRadius
            elseif (corner.mode == 3) then
                px = corner.x - unit.y * outerRadius
                py = corner.y + unit.x * outerRadius
            else
                px = corner.x - unit.x * outerRadius
                py = corner.y - unit.y * outerRadius
            end

            points[#points + 1] = { x = px, y = py }
        end
    end

    return points
end

local function _GetRoundedPerimeterT(px, py, x, y, w, h, radius)
    local right = x + w
    local bottom = y + h
    local r = _max(radius, 0)
    local straightTop = _max(w - r * 2, 0)
    local straightSide = _max(h - r * 2, 0)
    local quarter = _pi * 0.5 * r
    local perimeter = straightTop * 2 + straightSide * 2 + quarter * 4
    if (perimeter <= 0) then
        return 0
    end

    local distance
    if (px >= x + r and px <= right - r and py <= y + r) then
        distance = px - (x + r)
    elseif (px > right - r and py < y + r) then
        local angle = _atan2(py - (y + r), px - (right - r))
        distance = straightTop + (angle + _pi * 0.5) * r
    elseif (px >= right - r and py >= y + r and py <= bottom - r) then
        distance = straightTop + quarter + (py - (y + r))
    elseif (px > right - r and py > bottom - r) then
        local angle = _atan2(py - (bottom - r), px - (right - r))
        distance = straightTop + quarter + straightSide + angle * r
    elseif (px >= x + r and px <= right - r and py >= bottom - r) then
        distance = straightTop + quarter * 2 + straightSide + (right - r - px)
    elseif (px < x + r and py > bottom - r) then
        local angle = _atan2(py - (bottom - r), px - (x + r))
        distance = straightTop * 2 + quarter * 2 + straightSide + (angle - _pi * 0.5) * r
    elseif (px <= x + r and py >= y + r and py <= bottom - r) then
        distance = straightTop * 2 + quarter * 3 + straightSide + (bottom - r - py)
    else
        local angle = _atan2(py - (y + r), px - (x + r))
        distance = straightTop * 2 + quarter * 3 + straightSide * 2 + (angle + _pi) * r
    end

    return (distance / perimeter) % 1
end

-- Animated gradients deliberately retain plain cyclic RGB interpolation.
local function _GetCyclicGradientChannels(colors, t)
    local count = #colors
    local position = (t % 1) * count
    local index = _floor(position) + 1
    local fraction = position - (index - 1)
    local first = colors[index]
    local second = colors[(index % count) + 1]
    local inverse = 1 - fraction
    local r = first.r * inverse + second.r * fraction
    local g = first.g * inverse + second.g * fraction
    local b = first.b * inverse + second.b * fraction
    local a = first.a * inverse + second.a * fraction
    return _Round(r), _Round(g), _Round(b), _Round(a)
end

-- Animated geometry is independent of screen position and colors.
local ANIMATED_GEOMETRY_CACHE = { }
local ANIMATED_GEOMETRY_CACHE_SIZE = 24
local ANIMATED_GEOMETRY_CLOCK = 0
local ANIMATED_VERTEX_BUFFER = { }
local ANIMATED_VERTEX_BUFFER_LENGTH = 0

local function _AddAnimatedGeometryVertex(geometry, point, alpha, perimeterT)
    geometry[#geometry + 1] = point.x
    geometry[#geometry + 1] = point.y
    geometry[#geometry + 1] = alpha
    geometry[#geometry + 1] = perimeterT
end

local function _AddAnimatedGeometryTriangle(geometry, a, b, c, alphaA, alphaB, alphaC, ta, tb, tc)
    _AddAnimatedGeometryVertex(geometry, a, alphaA, ta)
    _AddAnimatedGeometryVertex(geometry, b, alphaB, tb)
    _AddAnimatedGeometryVertex(geometry, c, alphaC, tc)
end

local function _GetAnimatedGeometry(w, h, radius, thickness)
    local segments = (radius > 0) and _GetGradientSegmentCount(radius) or 0
    local key = w .. ':' .. h .. ':' .. radius .. ':' .. thickness .. ':' .. segments
    local cached = ANIMATED_GEOMETRY_CACHE[key]
    ANIMATED_GEOMETRY_CLOCK = ANIMATED_GEOMETRY_CLOCK + 1

    if cached then
        cached.used = ANIMATED_GEOMETRY_CLOCK
        return cached.vertices
    end

    local geometry = { }
    if (radius <= 0) then
        local outer = {
            { x = 0, y = 0 }, { x = w, y = 0 },
            { x = w, y = h }, { x = 0, y = h }
        }

        local inner = {
            { x = thickness, y = thickness },
            { x = w - thickness, y = thickness },
            { x = w - thickness, y = h - thickness },
            { x = thickness, y = h - thickness }
        }

        local perimeter = 2 * (w + h)
        local function tFor(point)
            if (point.y <= 0.001) then
                return point.x / perimeter
            end

            if (point.x >= w - 0.001) then
                return (w + point.y) / perimeter
            end

            if (point.y >= h - 0.001) then
                return (w + h + w - point.x) / perimeter
            end
            return (2 * w + h + h - point.y) / perimeter
        end

        for i = 1, 4 do
            local j = (i % 4) + 1
            local a, b, c, d = outer[i], outer[j], inner[j], inner[i]
            _AddAnimatedGeometryTriangle(geometry, a, b, c, 1, 1, 1, tFor(a), tFor(b), tFor(c))
            _AddAnimatedGeometryTriangle(geometry, a, c, d, 1, 1, 1, tFor(a), tFor(c), tFor(d))
        end
    else
        local contours = {
            _BuildRoundedContour(0, 0, w, h, radius, segments, MAX_EDGE_FADE),
            _BuildRoundedContour(0, 0, w, h, radius, segments, 0),
            _BuildRoundedContour(0, 0, w, h, radius, segments, -thickness),
            _BuildRoundedContour(0, 0, w, h, radius, segments, -(thickness + MAX_EDGE_FADE))
        }
        local alphaBands = { { 0, 1 }, { 1, 1 }, { 1, 0 } }
        local count = #contours[1]
        local perimeterTs = { }

        for bandIndex, contour in _ipairs(contours) do
            local values = { }
            perimeterTs[bandIndex] = values
            for i, point in _ipairs(contour) do
                values[i] = _GetRoundedPerimeterT(point.x, point.y, 0, 0, w, h, radius)
            end
        end

        for bandIndex = 1, 3 do
            local outer, inner = contours[bandIndex], contours[bandIndex + 1]
            local alphaOuter, alphaInner = alphaBands[bandIndex][1], alphaBands[bandIndex][2]
            local outerT, innerT = perimeterTs[bandIndex], perimeterTs[bandIndex + 1]

            for i = 1, count do
                local j = (i % count) + 1
                local a, b, c, d = outer[i], outer[j], inner[j], inner[i]
                local ta, tb, tc, td = outerT[i], outerT[j], innerT[j], innerT[i]
                _AddAnimatedGeometryTriangle(geometry, a, b, c, alphaOuter, alphaOuter, alphaInner, ta, tb, tc)
                _AddAnimatedGeometryTriangle(geometry, a, c, d, alphaOuter, alphaInner, alphaInner, ta, tc, td)
            end
        end
    end

    local count = 0
    local oldestKey, oldestUse
    for cacheKey, entry in _pairs(ANIMATED_GEOMETRY_CACHE) do
        count = count + 1
        if (not oldestUse or entry.used < oldestUse) then
            oldestKey, oldestUse = cacheKey, entry.used
        end
    end

    if (count >= ANIMATED_GEOMETRY_CACHE_SIZE and oldestKey) then
        ANIMATED_GEOMETRY_CACHE[oldestKey] = nil
    end

    ANIMATED_GEOMETRY_CACHE[key] = {
        vertices = geometry,
        used = ANIMATED_GEOMETRY_CLOCK
    }
    return geometry
end

local function _AppendAnimatedGeometry(vertices, geometry, x, y, colors, phase)
    local outputIndex = 1
    for i = 1, #geometry, 4 do
        local t = (geometry[i + 3] + phase) % 1
        local r, g, b, a = _GetCyclicGradientChannels(colors, t)
        vertices[outputIndex] = x + geometry[i]
        vertices[outputIndex + 1] = y + geometry[i + 1]
        vertices[outputIndex + 2] = r
        vertices[outputIndex + 3] = g
        vertices[outputIndex + 4] = b
        vertices[outputIndex + 5] = _Round(a * geometry[i + 2])
        outputIndex = outputIndex + 6
    end
    return outputIndex - 1
end

function surface.DrawGradientRoundedRect(x, y, w, h, radius, thickness, direction, colors)
    if (_type(direction) == 'table' and colors == nil) then
        colors = direction
        direction = thickness
        thickness = 1
    end

    x, y = _Round(x or 0), _Round(y or 0)
    w, h = _Round(w or 0), _Round(h or 0)
    if (w <= 0 or h <= 0) then
        return
    end

    colors = _PrepareGradientColors(colors)
    if (not colors) then
        return
    end

    radius = _min(_max(_Round(radius or 0), 0), _floor(w * 0.5), _floor(h * 0.5))
    thickness = _min(_max(_Round(thickness or 1), 1), _floor(_min(w, h) * 0.5))
    direction = (direction == 1) and 1 or 0

    local hasVisibleAlpha = false
    for _, color in _ipairs(colors) do
        if (color.a > 0) then
            hasVisibleAlpha = true
            break
        end
    end
    if (not hasVisibleAlpha) then
        return
    end

    local viewportWidth, viewportHeight = _ScrW(), _ScrH()
    if (x + w + MAX_EDGE_FADE <= 0 or y + h + MAX_EDGE_FADE <= 0 or x - MAX_EDGE_FADE >= viewportWidth or y - MAX_EDGE_FADE >= viewportHeight) then
        return
    end

    if (radius > 0) then
        thickness = _min(thickness, _max(radius - MAX_EDGE_FADE, 0))
        if (thickness <= 0) then
            return
        end
    end

    -- Geometry, interpolated colors and local-space static IMesh objects are cached.
    -- The mesh cache is independent of screen position; a model matrix moves
    -- the same GPU mesh wherever the rectangle is drawn.
    local geometryKey = w .. ':' .. h .. ':' .. radius .. ':' .. thickness .. ':' .. direction .. ':' .. #colors
    local geometry = _GetGradientGeometry(w, h, radius, thickness, direction, #colors)
    _DrawCachedGradientMesh(x, y, geometry, geometryKey, colors)
end

function surface.DrawAnimatedGradientRoundedRect(x, y, w, h, radius, thickness, direction, speed, colors)
    x, y, w, h = _Round(x or 0), _Round(y or 0), _Round(w or 0), _Round(h or 0)
    if (w <= 0 or h <= 0) then
        return
    end

    colors = _PrepareGradientColors(colors)
    if (not colors) then
        return
    end

    radius = _min(_max(_Round(radius or 0), 0), _floor(w * 0.5), _floor(h * 0.5))
    thickness = _min(_max(_Round(thickness or 1), 1), _floor(_min(w, h) * 0.5))
    direction = (direction == -1) and -1 or 1
    speed = _max(_tonumber(speed) or 0.5, 0)

    local visible = false
    for _, color in _ipairs(colors) do
        if (color.a > 0) then
            visible = true
            break
        end
    end

    if (not visible) then
        return
    end

    local viewportWidth, viewportHeight = _ScrW(), _ScrH()
    if (x + w + MAX_EDGE_FADE <= 0 or y + h + MAX_EDGE_FADE <= 0 or x - MAX_EDGE_FADE >= viewportWidth or y - MAX_EDGE_FADE >= viewportHeight) then
        return
    end

    local phase = (-_RealTime() * speed * direction) % 1

    if (radius > 0) then
        thickness = _min(thickness, _max(radius - MAX_EDGE_FADE, 0))
        if (thickness <= 0) then
            return
        end
    end

    local geometry = _GetAnimatedGeometry(w, h, radius, thickness)
    local vertices = ANIMATED_VERTEX_BUFFER
    local vertexLength = _AppendAnimatedGeometry(vertices, geometry, x, y, colors, phase)

    for i = vertexLength + 1, ANIMATED_VERTEX_BUFFER_LENGTH do
        vertices[i] = nil
    end
    ANIMATED_VERTEX_BUFFER_LENGTH = vertexLength
    _DrawGradientMesh(vertices)
end

local function _GetParentClip(panel)
    local clipLeft, clipTop, clipRight, clipBottom
    local parent = panel:GetParent()

    while _IsValid(parent) do
        local x, y = parent:LocalToScreen(0, 0)
        local width, height = parent:GetSize()

        if clipLeft then
            clipLeft = _max(clipLeft, x)
            clipTop = _max(clipTop, y)
            clipRight = _min(clipRight, x + width)
            clipBottom = _min(clipBottom, y + height)
        else
            clipLeft = x
            clipTop = y
            clipRight = x + width
            clipBottom = y + height
        end

        if (clipRight <= clipLeft or clipBottom <= clipTop) then
            return true, false
        end

        parent = parent:GetParent()
    end

    if clipLeft then
        return true, true, clipLeft, clipTop, clipRight, clipBottom
    end

    return false
end

local PanelMeta = FindMetaTable('Panel')
if PanelMeta then
    function PanelMeta:DrawOutlinedRoundedRect(x, y, w, h, radius, thickness, color)
        if (color and (color.a or 255) <= 0) then
            return
        end

        local normalizedWidth = _max(_Round(w), 0)
        local normalizedHeight = _max(_Round(h), 0)
        local normalizedRadius = _min(_max(_Round(radius or 0), 0), _floor(normalizedWidth * 0.5), _floor(normalizedHeight * 0.5))
        if (normalizedRadius <= 0) then
            return surface.DrawOutlinedRoundedRect(x, y, w, h, radius, thickness, color)
        end

        local panelAlpha = 255
        local alphaPanel = self
        while _IsValid(alphaPanel) do
            panelAlpha = panelAlpha * alphaPanel:GetAlpha() / 255
            if (panelAlpha <= 0) then
                return
            end

            alphaPanel = alphaPanel:GetParent()
        end

        local sourceColor = color or color_white
        local drawColor = self._outlinedRoundedRectAlphaColor
        if (not drawColor) then
            drawColor = _Color(0, 0, 0, 0)
            self._outlinedRoundedRectAlphaColor = drawColor
        end

        drawColor.r = sourceColor.r
        drawColor.g = sourceColor.g
        drawColor.b = sourceColor.b
        drawColor.a = (sourceColor.a or 255) * panelAlpha / 255

        if (drawColor.a <= 0) then
            return
        end

        local hasParentClip, hasVisibleParentClip, clipLeft, clipTop, clipRight, clipBottom = _GetParentClip(self)
        if (hasParentClip and not hasVisibleParentClip) then
            return
        end

        local screenX, screenY = self:LocalToScreen(x, y)
        if (hasParentClip) then
            _PushScissorRect(clipLeft, clipTop, clipRight, clipBottom)
            local result = surface.DrawOutlinedRoundedRect(screenX, screenY, w, h, radius, thickness, drawColor)
            _PopScissorRect()
            return result
        end

        return surface.DrawOutlinedRoundedRect(screenX, screenY, w, h, radius, thickness, drawColor)
    end

    function PanelMeta:DrawGradientRoundedRect(x, y, w, h, radius, thickness, direction, colors)
        if (_type(direction) == 'table' and colors == nil) then
            colors = direction
            direction = thickness
            thickness = 1
        end

        if (_type(colors) ~= 'table') then
            return
        end

        local colorCount = 0
        for _, sourceColor in _ipairs(colors) do
            if (_type(sourceColor) ~= 'table' or _type(sourceColor.r) ~= 'number' or _type(sourceColor.g) ~= 'number' or _type(sourceColor.b) ~= 'number') then
                return
            end

            colorCount = colorCount + 1
        end

        if (colorCount < 2) then
            return
        end

        local normalizedWidth = _max(_Round(w or 0), 0)
        local normalizedHeight = _max(_Round(h or 0), 0)
        if (normalizedWidth <= 0 or normalizedHeight <= 0) then
            return
        end

        local panelAlpha = 255
        local alphaPanel = self
        while _IsValid(alphaPanel) do
            panelAlpha = panelAlpha * alphaPanel:GetAlpha() / 255
            if (panelAlpha <= 0) then
                return
            end

            alphaPanel = alphaPanel:GetParent()
        end

        local drawColors = self._gradientRoundedRectColors
        if (not drawColors) then
            drawColors = { }
            self._gradientRoundedRectColors = drawColors
        end

        local alphaMultiplier = panelAlpha / 255
        for i, sourceColor in _ipairs(colors) do
            local drawColor = drawColors[i]
            if (not drawColor) then
                drawColor = _Color(0, 0, 0, 0)
                drawColors[i] = drawColor
            end

            drawColor.r = sourceColor.r
            drawColor.g = sourceColor.g
            drawColor.b = sourceColor.b
            drawColor.a = (sourceColor.a or 255) * alphaMultiplier
        end

        for i = colorCount + 1, #drawColors do
            drawColors[i] = nil
        end

        local hasParentClip, hasVisibleParentClip, clipLeft, clipTop, clipRight, clipBottom = _GetParentClip(self)
        if (hasParentClip and not hasVisibleParentClip) then
            return
        end

        local screenX, screenY = self:LocalToScreen(x, y)
        if (hasParentClip) then
            _PushScissorRect(clipLeft, clipTop, clipRight, clipBottom)
            local result = surface.DrawGradientRoundedRect(screenX, screenY, w, h, radius, thickness, direction, drawColors)
            _PopScissorRect()
            return result
        end

        return surface.DrawGradientRoundedRect(screenX, screenY, w, h, radius, thickness, direction, drawColors)
    end

    function PanelMeta:DrawAnimatedGradientRoundedRect(x, y, w, h, radius, thickness, direction, speed, colors)
        if (_type(colors) ~= 'table') then
            return
        end

        local count = 0
        for _, color in _ipairs(colors) do
            if (_type(color) ~= 'table' or _type(color.r) ~= 'number' or _type(color.g) ~= 'number' or _type(color.b) ~= 'number') then
                return
            end
            count = count + 1
        end

        if (count < 2) then
            return
        end

        local panelAlpha = 255
        local alphaPanel = self
        while _IsValid(alphaPanel) do
            panelAlpha = panelAlpha * alphaPanel:GetAlpha() / 255
            if (panelAlpha <= 0) then
                return
            end
            alphaPanel = alphaPanel:GetParent()
        end

        local drawColors = self._animatedGradientRoundedRectColors
        if (not drawColors) then
            drawColors = { }
            self._animatedGradientRoundedRectColors = drawColors
        end

        local alphaMultiplier = panelAlpha / 255
        for i, sourceColor in _ipairs(colors) do
            local drawColor = drawColors[i]
            if (not drawColor) then
                drawColor = _Color(0, 0, 0, 0)
                drawColors[i] = drawColor
            end
            drawColor.r, drawColor.g, drawColor.b = sourceColor.r, sourceColor.g, sourceColor.b
            drawColor.a = (sourceColor.a or 255) * alphaMultiplier
        end

        for i = count + 1, #drawColors do
            drawColors[i] = nil
        end

        local hasParentClip, hasVisibleParentClip, clipLeft, clipTop, clipRight, clipBottom = _GetParentClip(self)
        if (hasParentClip and not hasVisibleParentClip) then
            return
        end

        local screenX, screenY = self:LocalToScreen(x, y)
        if hasParentClip then
            _PushScissorRect(clipLeft, clipTop, clipRight, clipBottom)
            local result = surface.DrawAnimatedGradientRoundedRect(screenX, screenY, w, h, radius, thickness, direction, speed, drawColors)
            _PopScissorRect()
            return result
        end

        return surface.DrawAnimatedGradientRoundedRect(screenX, screenY, w, h, radius, thickness, direction, speed, drawColors)
    end
end
