-- Prinoth Extended Controls : écran de bord de la cabine Prinoth.
-- L'image fixe de l'écran est remplacée par une texture dessinée par le mod : le fond
-- retouché par Dylan + les jauges du mod en temps réel (treuil et fraise).
-- Fond, police et pictogrammes : DashboardData.lua (généré).

local function log(s) print("[Prinoth EC écran] " .. tostring(s)) end

local D = PEC_DASH_DATA
local PARAM = "06_Emissive"
local SIZE = 1024
local INIT_ROWS_PER_FRAME = 32
local UPDATE_PERIOD = 0.1
local REAPPLY_PERIOD = 2.0

-- Couleurs (reprises des jauges du panneau des outils)
local TEXT_RGB = { 222, 224, 228 }
local TRACK_RGB, TRACK_A = { 255, 255, 255 }, 0.32
local ARC_RGB = { 74, 167, 239 }
local DOT_CORE_RGB = { 32, 36, 44 }

-- ---------- Disposition (coordonnées dans la texture 1024 x 1024) ----------
local RING_R, RING_W = 23.5, 5.0
local COL_W = 80

local function tbox(cx, cy, font, w)
    w = w or COL_W
    return { x0 = cx - w / 2, x1 = cx + w / 2 - 1, y0 = cy - 13, y1 = cy + 13, cx = cx, cy = cy, font = font }
end

-- Case du treuil en haut à gauche : effort, câble, tours.
local WX, WY, WTOP, WBOT = { 300, 382, 464 }, 112, 66, 158
-- Case de la fraise en bas à droite (emplacements de l'écran d'origine) :
-- profondeur, vitesse de rotation, gavage ; articulation, chambre.
local TX1, TX2 = { 627, 702, 778 }, { 627, 702 }
local TY1, TY2 = 610, 710

local RINGS = {
    effort = { cx = WX[1], cy = WY },
    cable = { cx = WX[2], cy = WY },
    turns = { cx = WX[3], cy = WY },
    prof = { cx = TX1[1], cy = TY1 },
    rot = { cx = TX1[2], cy = TY1 },
    gav = { cx = TX1[3], cy = TY1 },
    art = { cx = TX2[1], cy = TY2 },
    chamber = { cx = TX2[2], cy = TY2 },
}
local TEXTS = {
    hours = tbox(WX[1], WTOP, "small"),
    mode = tbox(WX[2], WTOP, "big"),
    effort = tbox(WX[1], WBOT, "small"),
    cable = tbox(WX[2], WBOT, "small"),
    turns = tbox(WX[3], WBOT, "small"),
    prof = tbox(TX1[1], TY1 + 46, "small", 74),
    rot = tbox(TX1[2], TY1 + 46, "small", 74),
    gav = tbox(TX1[3], TY1 + 46, "small", 74),
    art = tbox(TX2[1], TY2 + 46, "small", 74),
    chamber = tbox(TX2[2], TY2 + 46, "small", 74),
}

-- ---------- Fond (3 octets par pixel, 4 caractères) ----------
local DIGIT = {}
for i = 1, #D.alphabet do DIGIT[D.alphabet:byte(i)] = i - 1 end
local ROWC = {}
local function decodeRow(y)
    local s = D.rows[y + 1]
    local r = {}
    local n = 0
    for i = 1, #s, 4 do
        local a, b, c, d = s:byte(i, i + 3)
        n = n + 1
        r[n] = ((DIGIT[a] * 91 + DIGIT[b]) * 91 + DIGIT[c]) * 91 + DIGIT[d]
    end
    return r
end
local function rowColors(y)
    local r = ROWC[y]
    if not r then r = decodeRow(y); ROWC[y] = r end
    return r
end
local function unpack8(v)
    return math.floor(v / 65536), math.floor(v / 256) % 256, v % 256
end
local function bg(x, y)
    if x < D.x0 or x > D.x1 or y < 0 or y >= SIZE then return 0, 0, 0 end
    return unpack8(rowColors(y)[x - D.x0 + 1])
end

-- ---------- Couleurs ----------
local VEC = {}
local function vec(r, g, b)
    r, g, b = math.floor(r + 0.5), math.floor(g + 0.5), math.floor(b + 0.5)
    local k = r * 65536 + g * 256 + b
    local v = VEC[k]
    if not v then v = Vector4:new(r, g, b, 255); VEC[k] = v end
    return v
end
local function clamp01(a) return a < 0 and 0 or (a > 1 and 1 or a) end
local function mix(r, g, b, c, a)
    return r + (c[1] - r) * a, g + (c[2] - g) * a, b + (c[3] - b) * a
end

-- ---------- Écriture dans la texture ----------
local S = { phase = "off" }
local function writeRegion(x0, y0, rows)
    local ok, err = pcall(TextureRenderTarget.writeColors, S.rt, rows, { offsetX = x0, offsetY = y0 })
    if not ok and not S.writeErr then S.writeErr = true; log("ERREUR writeColors : " .. tostring(err)) end
    return ok
end

-- ---------- Jauges circulaires ----------
local TWO_PI = 2 * math.pi
local atan2 = math.atan2 or math.atan
-- f : 0..1 ; ccw : sens anti-horaire ; sprite : pictogramme du centre (ou nil) ;
-- visible = false : on remet le fond (pas de treuil).
local function drawRing(slot, f, ccw, sprite, visible)
    local cx, cy, rr = slot.cx, slot.cy, RING_R
    local x0, y0 = math.floor(cx - 32), math.floor(cy - 32)
    local x1, y1 = x0 + 63, y0 + 63
    f = clamp01(f or 0)
    local endA = f * TWO_PI
    local ex = cx + rr * math.sin(ccw and -endA or endA)
    local ey = cy - rr * math.cos(endA)
    local hw = RING_W / 2
    local buf = {}
    for y = y0, y1 do
        local row = {}
        for x = x0, x1 do
            local r, g, b = bg(x, y)
            row[#row + 1] = { r, g, b }
        end
        buf[#buf + 1] = row
    end
    if visible then
        for j, row in ipairs(buf) do
            local py = y0 + j - 1 + 0.5 - cy
            for i, c in ipairs(row) do
                local px = x0 + i - 1 + 0.5 - cx
                local d = math.sqrt(px * px + py * py)
                local band = clamp01(hw + 0.5 - math.abs(d - rr))
                if band > 0 then
                    c[1], c[2], c[3] = mix(c[1], c[2], c[3], TRACK_RGB, band * TRACK_A)
                    if f > 0 then
                        local a = atan2(px, -py)
                        if ccw then a = -a end
                        if a < 0 then a = a + TWO_PI end
                        if a <= endA then c[1], c[2], c[3] = mix(c[1], c[2], c[3], ARC_RGB, band) end
                    end
                end
                -- point de fin : anneau bleu, centre sombre
                local dx, dy = x0 + i - 1 + 0.5 - ex, y0 + j - 1 + 0.5 - ey
                local de = math.sqrt(dx * dx + dy * dy)
                if de < 6 then
                    c[1], c[2], c[3] = mix(c[1], c[2], c[3], ARC_RGB, clamp01(5.0 - de + 0.5))
                    c[1], c[2], c[3] = mix(c[1], c[2], c[3], DOT_CORE_RGB, clamp01(2.4 - de + 0.5))
                end
            end
        end
        -- pictogramme du centre (pixels : dx, dy, r, g, b, a)
        local sp = sprite and D.sprites[sprite]
        if sp then
            for k = 1, #sp, 6 do
                local i, j = math.floor(cx + sp[k] + 0.5) - x0 + 1, math.floor(cy + sp[k + 1] + 0.5) - y0 + 1
                local c = buf[j] and buf[j][i]
                if c then c[1], c[2], c[3] = mix(c[1], c[2], c[3], { sp[k + 2], sp[k + 3], sp[k + 4] }, sp[k + 5] / 255) end
            end
        end
    end
    local rows = {}
    for j, row in ipairs(buf) do
        local out = {}
        for i, c in ipairs(row) do out[i] = vec(c[1], c[2], c[3]) end
        rows[j] = out
    end
    writeRegion(x0, y0, rows)
end

-- ---------- Texte ----------
-- Pose un texte dans un tampon (buf[j][i] = {r, g, b}, origine bx0, by0).
local function glyphsInto(buf, bx0, by0, set, text, startX, cy)
    local h, w = #buf, #buf[1]
    local list, width = {}, 0
    for ch in tostring(text or ""):gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        local g = set.glyphs[ch]
        list[#list + 1] = { g = g, x = width }
        width = width + (g and g.adv or 5)
    end
    if startX == nil then return width end
    local top = cy - set.capmid
    for _, it in ipairs(list) do
        local g = it.g
        if g and g.w > 0 then
            local gx = math.floor(startX + it.x + g.ox + 0.5)
            local gy0 = math.floor(top + g.oy + 0.5)
            for gy = 0, g.h - 1 do
                local yy = gy0 + gy - by0
                if yy >= 0 and yy < h then
                    for gxx = 0, g.w - 1 do
                        local a = g.a:byte(gy * g.w + gxx + 1) - 48
                        if a > 0 then
                            local xx = gx + gxx - bx0
                            if xx >= 0 and xx < w then
                                local c = buf[yy + 1][xx + 1]
                                c[1], c[2], c[3] = mix(c[1], c[2], c[3], TEXT_RGB, a / 9)
                            end
                        end
                    end
                end
            end
        end
    end
    return width
end

local function bgBuffer(x0, y0, w, h)
    local buf = {}
    for j = 0, h - 1 do
        local row = {}
        for i = 0, w - 1 do
            local r, g, b = bg(x0 + i, y0 + j)
            row[i + 1] = { r, g, b }
        end
        buf[j + 1] = row
    end
    return buf
end

local function flush(buf, x0, y0)
    local rows = {}
    for j, row in ipairs(buf) do
        local out = {}
        for i, c in ipairs(row) do out[i] = vec(c[1], c[2], c[3]) end
        rows[j] = out
    end
    writeRegion(x0, y0, rows)
end

-- texte centré dans sa case
local function drawText(box, text)
    local set = D[box.font]
    local x0, y0 = math.floor(box.x0), math.floor(box.y0)
    local w, h = math.floor(box.x1) - x0 + 1, math.floor(box.y1) - y0 + 1
    local buf = bgBuffer(x0, y0, w, h)
    local width = glyphsInto(buf, x0, y0, set, text)
    glyphsInto(buf, x0, y0, set, text, box.cx - width / 2, box.cy)
    flush(buf, x0, y0)
end

-- ---------- Inclinomètre : silhouettes qui penchent, point bleu qui glisse sur le trait ----------
local INCL = { x0 = 254, y0 = 686, x1 = 446, y1 = 731, maxDeg = 30, dotTravel = 14 }
-- Pose la silhouette tournée de `deg` degrés (sens anti-horaire à l'écran) autour du curseur.
-- shift : décalage horizontal (px) ; free = pas de zone protégée (curseur lui-même)
local function silhouetteInto(buf, sp, deg, shift, free)
    deg = math.max(-INCL.maxDeg, math.min(INCL.maxDeg, deg))
    local pxc = sp.px + (shift or 0)
    local th = math.rad(deg)
    local c, s = math.cos(th), math.sin(th)
    local p, w, h = sp.p, sp.w, sp.h
    local function at(i, j)                     -- pixel de la silhouette (0..w-1, 0..h-1)
        if i < 0 or j < 0 or i >= w or j >= h then return 0, 0, 0, 0 end
        local k = (j * w + i) * 4
        return p[k + 1], p[k + 2], p[k + 3], p[k + 4]
    end
    local R = free and 9 or 34
    for y = math.floor(sp.py - R), math.floor(sp.py + 10) do
        local row = buf[y - INCL.y0 + 1]
        if row then
            for x = math.floor(pxc - R), math.floor(pxc + R) do
                local cell = row[x - INCL.x0 + 1]
                -- le trait du curseur reste toujours au-dessus de la silhouette
                local cursor = not free and y >= sp.py - 1
                if cell and not cursor then
                    local ox, oy = x + 0.5 - pxc, y + 0.5 - sp.py
                    -- rotation inverse : position dans la silhouette d'origine
                    local sx, sy = ox * c - oy * s, ox * s + oy * c
                    local fx, fy = sx - sp.x0 - 0.5, sy - sp.y0 - 0.5
                    local ix, iy = math.floor(fx), math.floor(fy)
                    local tx, ty = fx - ix, fy - iy
                    if ix >= -1 and iy >= -1 and ix < w and iy < h then
                        local r1, g1, b1, a1 = at(ix, iy)
                        local r2, g2, b2, a2 = at(ix + 1, iy)
                        local r3, g3, b3, a3 = at(ix, iy + 1)
                        local r4, g4, b4, a4 = at(ix + 1, iy + 1)
                        local w1, w2, w3, w4 = (1 - tx) * (1 - ty), tx * (1 - ty), (1 - tx) * ty, tx * ty
                        local a = (a1 * w1 + a2 * w2 + a3 * w3 + a4 * w4) / 255
                        if a > 0.01 then
                            local na = a * 255
                            local r = (r1 * a1 * w1 + r2 * a2 * w2 + r3 * a3 * w3 + r4 * a4 * w4) / na
                            local g = (g1 * a1 * w1 + g2 * a2 * w2 + g3 * a3 * w3 + g4 * a4 * w4) / na
                            local b = (b1 * a1 * w1 + b2 * a2 * w2 + b3 * a3 * w3 + b4 * a4 * w4) / na
                            cell[1], cell[2], cell[3] = mix(cell[1], cell[2], cell[3], { r, g, b }, a > 1 and 1 or a)
                        end
                    end
                end
            end
        end
    end
end

-- rollDeg / pitchDeg : angles signés de la machine.
local function drawInclinometer(rollDeg, pitchDeg)
    local x0, y0 = INCL.x0, INCL.y0
    local buf = bgBuffer(x0, y0, INCL.x1 - x0 + 1, INCL.y1 - y0 + 1)
    silhouetteInto(buf, D.incl.roll, -rollDeg)
    silhouetteInto(buf, D.incl.pitch, -pitchDeg)   -- en montée, la dameuse lève le nez
    -- point bleu : glisse le long du trait vers le côté le plus bas (comme une bille)
    local function dotShift(ccwDeg)
        local f = math.max(-1, math.min(1, ccwDeg / INCL.maxDeg))
        return -f * INCL.dotTravel
    end
    silhouetteInto(buf, D.incl.rollDot, 0, dotShift(-rollDeg), true)
    silhouetteInto(buf, D.incl.pitchDot, 0, dotShift(pitchDeg), true)
    local set = D.small
    glyphsInto(buf, x0, y0, set, string.format("%d°", math.floor(math.abs(rollDeg) + 0.5)), 314, 714)
    glyphsInto(buf, x0, y0, set, string.format("%d°", math.floor(math.abs(pitchDeg) + 0.5)), 400, 714)
    flush(buf, x0, y0)
end

-- ---------- Centre du compte-tours : heures, km, vitesse, frein de parc, point mort ----------
local TACH = { right = 545, x0 = 436, x1 = 588, y0 = 836, y1 = 902, hoursY = 850, kmY = 870, speedY = 888 }
local TICONS = { x0 = 486, x1 = 574, y0 = 921, y1 = 956, parkX = 511, neutralX = 551.5, y = 938 }

-- pictogramme (pixels dx, dy, r, g, b, a) posé dans un tampon
local function spriteInto(buf, bx0, by0, sp, cx, cy)
    for k = 1, #sp, 6 do
        local i, j = math.floor(cx + sp[k] + 0.5) - bx0 + 1, math.floor(cy + sp[k + 1] + 0.5) - by0 + 1
        local c = buf[j] and buf[j][i]
        if c then c[1], c[2], c[3] = mix(c[1], c[2], c[3], { sp[k + 2], sp[k + 3], sp[k + 4] }, sp[k + 5] / 255) end
    end
end

-- nombre en gros + unité en petit, alignés à droite (comme l'écran d'origine)
local function valueUnitInto(buf, bx0, by0, num, unit, right, cy)
    local wn = glyphsInto(buf, bx0, by0, D.num, num)
    local wu = glyphsInto(buf, bx0, by0, D.unit, unit)
    local x = right - (wn + wu)
    glyphsInto(buf, bx0, by0, D.num, num, x, cy)
    glyphsInto(buf, bx0, by0, D.unit, unit, x + wn, cy + 2.5)
end

local function drawTachCenter(m)
    local x0, y0 = TACH.x0, TACH.y0
    local buf = bgBuffer(x0, y0, TACH.x1 - x0 + 1, TACH.y1 - y0 + 1)
    local function dec(v) return (string.format("%.1f", v):gsub("%.", m.dec or ",")) end
    valueUnitInto(buf, x0, y0, dec(m.hours), " h", TACH.right, TACH.hoursY)
    -- km : nombre + unité en petit, comme les heures et la vitesse
    local kn = dec(m.km)
    local wn = glyphsInto(buf, x0, y0, D.km, kn)
    local wu = glyphsInto(buf, x0, y0, D.unit, " km")
    glyphsInto(buf, x0, y0, D.km, kn, TACH.right - wn - wu, TACH.kmY)
    glyphsInto(buf, x0, y0, D.unit, " km", TACH.right - wu, TACH.kmY + 1.5)
    valueUnitInto(buf, x0, y0, string.format("%d", math.floor(m.kmh + 0.5)), " km/h", TACH.right, TACH.speedY)
    flush(buf, x0, y0)
end

local function drawTachIcons(parked, neutral)
    local x0, y0 = TICONS.x0, TICONS.y0
    local buf = bgBuffer(x0, y0, TICONS.x1 - x0 + 1, TICONS.y1 - y0 + 1)
    if parked then spriteInto(buf, x0, y0, D.sprites.park, TICONS.parkX, TICONS.y) end
    if neutral then spriteInto(buf, x0, y0, D.sprites.neutral, TICONS.neutralX, TICONS.y) end
    flush(buf, x0, y0)
end

-- ---------- Outils en vert : lame (niveau automatique actif, autre mod) et fraise baissée ----------
-- Teinte verte qui garde le modelé de l'image et laisse le fond sombre intact.
local function tintImplement(buf, x0, y0, kind)
    for j, row in ipairs(buf) do
        for i, c in ipairs(row) do
            local x, y = x0 + i - 1, y0 + j - 1
            local inside
            if kind == "blade" then
                inside = (x >= 271 and x <= 306 and y >= 237 and y <= 270)
                    or (x >= 316 and x <= 455 and y >= 327 and y <= 361)
            else
                inside = (x >= 472 and x <= 502 and y >= 245 and y <= 270)
                    or (x >= 305 and x <= 468 and y >= 575 and y <= 609)
            end
            if inside then
                local l = (c[1] + c[2] + c[3]) / 3
                local a = clamp01((l - 75) / 55)
                c[1], c[2], c[3] = mix(c[1], c[2], c[3], { l * 0.30, math.min(255, l * 1.24), l * 0.35 }, a)
            end
        end
    end
end
local function drawImplementBox(x0, y0, x1, y1, kind, active)
    local buf = bgBuffer(x0, y0, x1 - x0 + 1, y1 - y0 + 1)
    if active then tintImplement(buf, x0, y0, kind) end
    flush(buf, x0, y0)
end
local function drawBladeStatus(active)
    drawImplementBox(271, 237, 306, 270, "blade", active)
    drawImplementBox(316, 327, 455, 361, "blade", active)
end
-- Fraise baissée : petite icône et fraise de la vue de dessus. Les ailerons et les feux de
-- travail 3, posés sur la même zone, sont redessinés par-dessus avec la même teinte.
local function drawTillerStatus(active)
    drawImplementBox(472, 245, 502, 270, "tiller", active)
    drawImplementBox(305, 575, 468, 609, "tiller", active)
end

-- ---------- Ailerons de la fraise (vue de dessus) : verts quand ils sont baissés ----------
local ARROW_RGB = { 168, 216, 44 }
local FLAP_BOX = {
    left = { x0 = 262, y0 = 566, x1 = 320, y1 = 600, tab = "leftTab", arrow = "leftArrow", down = "leftDown" },
    right = { x0 = 452, y0 = 566, x1 = 510, y1 = 600, tab = "rightTab", arrow = "rightArrow", down = "rightDown" },
}
local function drawFlap(side, down, tillerDown)
    local b = FLAP_BOX[side]
    local buf = bgBuffer(b.x0, b.y0, b.x1 - b.x0 + 1, b.y1 - b.y0 + 1)
    if tillerDown then tintImplement(buf, b.x0, b.y0, "tiller") end
    local function cell(x, y) return buf[y - b.y0 + 1] and buf[y - b.y0 + 1][x - b.x0 + 1] end
    if tillerDown and not down then
        -- aileron relevé : il garde son gris d'origine, seule la fraise passe en vert
        local tab = D.flaps[b.tab]
        for k = 1, #tab, 4 do
            local c = cell(tab[k], tab[k + 1])
            if c then c[1], c[2], c[3] = bg(tab[k], tab[k + 1]) end
        end
    end
    if down then
        -- aileron levé de l'image retiré (fond à sa place), puis aileron déplié en vert
        local tab = D.flaps[b.tab]
        for k = 1, #tab, 4 do
            local c = cell(tab[k], tab[k + 1])
            if c then
                local r, g, bb = bg(tab[k] + (side == "left" and -4 or 14), tab[k + 1])
                c[1], c[2], c[3] = r, g, bb
            end
        end
        local p = D.flaps[b.down]
        for k = 1, #p, 6 do
            local c = cell(p[k], p[k + 1])
            if c then c[1], c[2], c[3] = mix(c[1], c[2], c[3], { p[k + 2], p[k + 3], p[k + 4] }, p[k + 5] / 255) end
        end
        -- flèche du même côté en vert clair
        local a = D.flaps[b.arrow]
        local ax = side == "left" and 294 or 477      -- colonne de fond sombre à côté de la flèche
        for k = 1, #a, 4 do
            local c = cell(a[k], a[k + 1])
            if c then
                local r, g, bb = bg(ax, a[k + 1])
                c[1], c[2], c[3] = mix(r, g, bb, ARROW_RGB, a[k + 3])
            end
        end
    end
    flush(buf, b.x0, b.y0)
end

-- ---------- Gyrophares : icône en bas à droite + ronds orange sur la vue de la machine ----------
local BEACON = { x0 = 772, y0 = 830, x1 = 820, y1 = 874, cx = 796, cy = 852 }
local function drawBeacon(on)
    local b = BEACON
    local buf = bgBuffer(b.x0, b.y0, b.x1 - b.x0 + 1, b.y1 - b.y0 + 1)
    if on then spriteInto(buf, b.x0, b.y0, D.sprites.beacon, b.cx, b.cy) end
    flush(buf, b.x0, b.y0)
end

-- ---------- Feux de la machine (vue de dessus) et icônes des feux ----------
-- Une seule zone pour les ronds des gyrophares, les feux de position et les phares de travail.
local LAMPS_POS = { { 351.1, 424.6 }, { 422.6, 425.4 } }                    -- touche « Lumières »
local LAMPS_WORK = { { 359.1, 395.2 }, { 414.2, 395.5 }, { 363.3, 407.3 },
    { 375.0, 406.0 }, { 398.8, 405.6 }, { 410.5, 407.0 } }                    -- phares de travail 1
local LAMPS_WORK2 = { { 349.4, 435.1 }, { 424.7, 435.1 }, { 363.5, 439.5 },
    { 375.2, 439.4 }, { 399.0, 439.2 }, { 410.2, 439.0 } }                    -- phares de travail 2
local LAMP_TURN_L, LAMP_TURN_R = { 353.0, 413.5 }, { 415.9, 413.2 }          -- clignotants / warnings
local MLIGHTS = { x0 = 338, y0 = 384, x1 = 436, y1 = 450 }
local POSICON = { x0 = 774, y0 = 800, x1 = 818, y1 = 829, cx = 796, cy = 815 }
local HBICON = { x0 = 774, y0 = 871, x1 = 818, y1 = 900, cx = 796, cy = 886 }

local function drawMachineLights(beacon, pos, work, work2, turnL, turnR)
    local b = MLIGHTS
    local buf = bgBuffer(b.x0, b.y0, b.x1 - b.x0 + 1, b.y1 - b.y0 + 1)
    if not beacon then
        local p = D.flaps.dotsOff
        for k = 1, #p, 3 do
            local c = buf[p[k + 1] - b.y0 + 1] and buf[p[k + 1] - b.y0 + 1][p[k] - b.x0 + 1]
            if c then c[1], c[2], c[3] = p[k + 2], p[k + 2], p[k + 2] end
        end
    end
    if pos then for _, l in ipairs(LAMPS_POS) do spriteInto(buf, b.x0, b.y0, D.sprites.glow, l[1], l[2]) end end
    if work then for _, l in ipairs(LAMPS_WORK) do spriteInto(buf, b.x0, b.y0, D.sprites.glow, l[1], l[2]) end end
    if work2 then for _, l in ipairs(LAMPS_WORK2) do spriteInto(buf, b.x0, b.y0, D.sprites.glow, l[1], l[2]) end end
    if turnL then spriteInto(buf, b.x0, b.y0, D.sprites.glowOrange, LAMP_TURN_L[1], LAMP_TURN_L[2]) end
    if turnR then spriteInto(buf, b.x0, b.y0, D.sprites.glowOrange, LAMP_TURN_R[1], LAMP_TURN_R[2]) end
    flush(buf, b.x0, b.y0)
end

-- phares de travail 3 : feux isolés plus bas sur la machine (une petite zone par feu)
local LAMPS_WORK3 = { { 367.2, 473.3 }, { 406.9, 473.1 }, { 387.2, 526.6 }, { 353.1, 594.7 }, { 420.6, 594.4 } }
local function drawWork3(on, tillerDown)
    for _, l in ipairs(LAMPS_WORK3) do
        local x0, y0 = math.floor(l[1]) - 10, math.floor(l[2]) - 10
        local buf = bgBuffer(x0, y0, 21, 21)
        if tillerDown then tintImplement(buf, x0, y0, "tiller") end
        if on then spriteInto(buf, x0, y0, D.sprites.glow, l[1], l[2]) end
        flush(buf, x0, y0)
    end
end

-- ---------- Flèches des clignotants sous le compte-tours ----------
-- positions relevées sur l'écran d'origine (de part et d'autre du bas du compte-tours)
local TURN_ARROWS = { left = { x0 = 416, y0 = 928, x1 = 448, y1 = 951, cx = 432, cy = 940 },
                      right = { x0 = 576, y0 = 928, x1 = 608, y1 = 951, cx = 592, cy = 939 } }
-- pixels des flèches (coordonnées absolues) pour les composer par-dessus la bande du compte-tours
local ARROW_PIX = {}
local function arrowPixels(side, on)
    local key = side .. tostring(on)
    local m = ARROW_PIX[key]
    if m then return m end
    m = {}
    local b = TURN_ARROWS[side]
    local sp = D.sprites["turn" .. (side == "left" and "L" or "R") .. (on and "On" or "Off")]
    for k = 1, #sp, 6 do
        local x, y = math.floor(b.cx + sp[k] + 0.5), math.floor(b.cy + sp[k + 1] + 0.5)
        m[x * 2048 + y] = { sp[k + 2], sp[k + 3], sp[k + 4], sp[k + 5] / 255 }
    end
    ARROW_PIX[key] = m
    return m
end
S.arrowOn = { left = false, right = false }
local tachPixel   -- défini avec le compte-tours (bande + aiguille)
local function arrowOver(x, y, cr, cg, cb)
    for side, b in pairs(TURN_ARROWS) do
        if x >= b.x0 and x <= b.x1 and y >= b.y0 and y <= b.y1 then
            local p = arrowPixels(side, S.arrowOn[side])[x * 2048 + y]
            if p then cr, cg, cb = mix(cr, cg, cb, p, p[4]) end
        end
    end
    return cr, cg, cb
end
local function drawTurnArrow(side, on)
    S.arrowOn[side] = on
    local b = TURN_ARROWS[side]
    local rows = {}
    for y = b.y0, b.y1 do
        local row = {}
        for x = b.x0, b.x1 do
            local cr, cg, cb = bg(x, y)
            if tachPixel then cr, cg, cb = tachPixel(x, y, cr, cg, cb) end
            cr, cg, cb = arrowOver(x, y, cr, cg, cb)
            row[#row + 1] = vec(cr, cg, cb)
        end
        rows[#rows + 1] = row
    end
    writeRegion(b.x0, b.y0, rows)
end

-- ---------- Jauge de carburant (arc extérieur à droite du compte-tours) ----------
local FUEL = { x0 = 674, y0 = 796, x1 = 711, y1 = 917 }
local FUEL_EMPTY_RGB = { 128, 130, 136 }
local FUEL_LOW_RGB = { 255, 96, 40 }
local function drawFuel(f)
    local b = FUEL
    local buf = bgBuffer(b.x0, b.y0, b.x1 - b.x0 + 1, b.y1 - b.y0 + 1)
    local arc, bgc = D.flaps.fuelArc, D.flaps.fuelBg
    local low = f <= 0.2
    for k = 1, #arc, 4 do
        local c = buf[arc[k + 1] - b.y0 + 1] and buf[arc[k + 1] - b.y0 + 1][arc[k] - b.x0 + 1]
        if c then
            local t, a = arc[k + 2], arc[k + 3]
            if t > f then
                c[1], c[2], c[3] = mix(bgc[1], bgc[2], bgc[3], FUEL_EMPTY_RGB, a)
            elseif low then
                c[1], c[2], c[3] = mix(bgc[1], bgc[2], bgc[3], FUEL_LOW_RGB, a)
            end
        end
    end
    flush(buf, b.x0, b.y0)
end

-- ---------- Compte-tours : bande bleue + aiguille (régime du moteur du jeu) ----------
-- Centre et rayons relevés sur l'image ; graduations « x100 tr/min » : 8 à 163,3°, +15,12° par 100 tr/min.
local TACHO = { cx = 510.9, cy = 885.2, r0 = 104, r1 = 134.5, rn = 145, start = 120, a8 = 163.3, perStep = 15.115,
                minV = 7, maxV = 23, yMax = 951 }
local BAND_RGB, BAND_A = { 46, 104, 170 }, 0.42
local NEEDLE_RGB = { 70, 172, 250 }

local function tachAngle(v)                       -- v en centaines de tr/min
    v = math.max(TACHO.minV, math.min(TACHO.maxV, v))
    return TACHO.a8 + (v - 8) * TACHO.perStep
end

-- Couleur d'un pixel de l'anneau : fond + bande bleue (jusqu'au régime) + aiguille.
tachPixel = function(x, y, cr, cg, cb)
    local T = TACHO
    local needleA = S.needleA
    if not needleA then return cr, cg, cb end
    local dx, dy = x + 0.5 - T.cx, y + 0.5 - T.cy
    local r = math.sqrt(dx * dx + dy * dy)
    if r < T.r0 - 0.5 or r > T.rn + 0.5 then return cr, cg, cb end
    local a = math.deg(atan2(dy, dx)) % 360
    if a < 90 then a = a + 360 end
    if a < T.start then return cr, cg, cb end
    if r <= T.r1 and a <= needleA then
        local edge = math.min(1, r - T.r0 + 0.5, T.r1 - r + 0.5)
        cr, cg, cb = mix(cr, cg, cb, BAND_RGB, BAND_A * math.max(0, edge))
    end
    local rad = math.rad(needleA)
    local nx, ny = math.cos(rad), math.sin(rad)
    local along = dx * nx + dy * ny
    if along > T.r0 - 1 and along < T.rn then
        local dist = math.abs(-dx * ny + dy * nx)
        local k = math.max(0, math.min(1, 1.9 - dist))
        if k > 0 then cr, cg, cb = mix(cr, cg, cb, NEEDLE_RGB, k) end
    end
    return cr, cg, cb
end

-- Redessine la partie de l'anneau comprise entre les angles aLo et aHi (degrés),
-- par segments de lignes (le centre du compteur n'est jamais touché).
local function drawTachSector(aLo, aHi, needleA)
    local T = TACHO
    S.needleA = needleA
    local rIn2, rOut2 = (T.r0 - 1) ^ 2, (T.rn + 1) ^ 2
    for y = math.floor(T.cy - T.rn - 1), math.min(T.yMax, math.ceil(T.cy + T.rn + 1)) do
        local dy = y + 0.5 - T.cy
        if rOut2 - dy * dy > 0 then
            local xo = math.sqrt(rOut2 - dy * dy)
            local xi = rIn2 - dy * dy > 0 and math.sqrt(rIn2 - dy * dy) or 0
            for _, seg in ipairs({ { -xo, -xi }, { xi, xo } }) do
                local runX, run = nil, nil
                local function flushRun()
                    if run and #run > 0 then writeRegion(runX, y, { run }) end
                    run, runX = nil, nil
                end
                for x = math.floor(T.cx + seg[1]), math.ceil(T.cx + seg[2]) do
                    local dx = x + 0.5 - T.cx
                    local a = math.deg(atan2(dy, dx)) % 360
                    if a < 90 then a = a + 360 end
                    if a >= aLo and a <= aHi then
                        local cr, cg, cb = tachPixel(x, y, bg(x, y))
                        cr, cg, cb = arrowOver(x, y, cr, cg, cb)
                        if not run then run, runX = {}, x end
                        run[#run + 1] = vec(cr, cg, cb)
                    else
                        flushRun()
                    end
                end
                flushRun()
            end
        end
    end
end

local function drawIcon(box, sprite, on)
    local buf = bgBuffer(box.x0, box.y0, box.x1 - box.x0 + 1, box.y1 - box.y0 + 1)
    if on then spriteInto(buf, box.x0, box.y0, sprite, box.cx, box.cy) end
    flush(buf, box.x0, box.y0)
end

-- ---------- Véhicule ----------
local function valid(v)
    return v and v.vehicleBody ~= nil and Object.isValid(v.vehicleBody.id)
end
local function localVehicle()
    if not g_scenario or not g_vehicleManager then return nil end
    return g_vehicleManager:getVehicleForUser(g_scenario:getLocalPlayer())
end
local function nameOf(v)
    local n
    pcall(function()
        local dt = rawget(v, "_dataTable") or v._dataTable
        n = (dt and dt.contentName) or v.contentName or v.name
    end)
    return tostring(n or ""):lower()
end
local function isPrinoth(v)
    local n = nameOf(v)
    return n:find("leitwolf", 1, true) or n:find("bison", 1, true) or n:find("husky", 1, true)
end

-- Matériau de l'écran de la cabine (instance gardée par le composant des lumières).
local function displayMaterial(root)
    local meshId = Actor.getSceneComponent(root.vehicleBody, "SK_Cab")
    if not meshId then return nil end
    local lc = VehicleLightComponent and root:getComponentOfType(VehicleLightComponent)
    local cache = lc and rawget(lc, "_materialInstancesByKey")
    return cache and cache[meshId] and cache[meshId]["Prinoth_Display"]
end

local function createTarget()
    local TR = TextureRenderTarget
    local ok, rt = pcall(TR.createRenderTarget2D, Vector2:new(SIZE, SIZE), "rgba8_srgb")
    if ok and rt then return rt end
    ok, rt = pcall(TR.createRenderTarget2D, Vector2:new(SIZE, SIZE))
    if ok and rt then return rt end
    log("ERREUR création de la texture : " .. tostring(rt))
    return nil
end

-- Remplit la texture avec le fond, quelques lignes par image.
local BLACK = vec(0, 0, 0)
local function initStep()
    local y0 = S.initY
    local n = math.min(INIT_ROWS_PER_FRAME, SIZE - y0)
    local rows = {}
    for j = 0, n - 1 do
        local y = y0 + j
        local row = {}
        for x = 1, D.x0 do row[x] = BLACK end
        local rc = ROWC[y] or decodeRow(y)
        for i = 1, #rc do row[D.x0 + i] = vec(unpack8(rc[i])) end
        for x = D.x1 + 2, SIZE do row[x] = BLACK end
        rows[j + 1] = row
    end
    writeRegion(0, y0, rows)
    S.initY = y0 + n
    return S.initY >= SIZE
end

-- ---------- Mise à jour des jauges ----------
-- ---------- Bandeau du haut : température, date / heure, pseudo du joueur ----------
local TOPBAR = {
    temp = { x0 = 300, y0 = 12, x1 = 392, y1 = 42, right = 376, cy = 27.5 },
    clock = { x0 = 521, y0 = 15, x1 = 549, y1 = 43, cx = 535, cy = 29.5 },
    date = { x0 = 551, y0 = 12, x1 = 640, y1 = 42, x = 553, cy1 = 22.5, cy2 = 34 },
    user = { x0 = 680, y0 = 13, x1 = 709, y1 = 45, cx = 694.5, cy = 29.5 },
    name = { x0 = 711, y0 = 18, x1 = 829, y1 = 44, x = 713, cy = 31.5, maxW = 114 },
}
local function topBuffer(b) return bgBuffer(b.x0, b.y0, b.x1 - b.x0 + 1, b.y1 - b.y0 + 1) end

local function environment()
    local env
    pcall(function() env = g_scenario and g_scenario.environment end)
    if env == nil then pcall(function() env = g_environment end) end
    return env
end

-- température affichée par le jeu pour la situation météo en cours (°C)
local function currentTemperature()
    -- Mod de température (facultatif) : température locale selon l'altitude, comme dans son HUD.
    if Console and type(Console.temperature) == "function" then
        local ok, text = pcall(Console.temperature)
        if ok and type(text) == "string" then
            local n = text:match("At your position %b():%s*([%+%-]?[%d%.,]+)")
            if n then
                local v = tonumber((n:gsub(",", ".")))
                if v then return v end
            end
        end
    end
    local tm = TemperatureMod
    if type(tm) == "table" and type(tm.getTemperatureC) == "function" then
        local ok, v = pcall(tm.getTemperatureC)
        if ok and tonumber(v) then return tonumber(v) end
    end
    local env = environment()
    if not env then return nil end
    local t
    pcall(function()
        if WRS_WeatherForecast and WRS_WeatherForecast.getDisplayTemperatureCForSituation then
            t = WRS_WeatherForecast.getDisplayTemperatureCForSituation(env, env.weatherSituationKey)
        end
    end)
    if t == nil then
        pcall(function() t = env.weatherSituations[env.weatherSituationKey].displayTemperatureC end)
    end
    if t == nil then
        pcall(function() t = env:getWeatherSituation().displayTemperatureC end)
    end
    return tonumber(t)
end

-- date et heure du jeu : « JJ.MM.AA » et « HH:MM »
local function currentDateTime()
    local env = environment()
    if not env then return nil, nil end
    local dateTxt, timeTxt
    pcall(function()
        local dt = env.date
        if type(dt) == "table" and dt.day and dt.month and dt.year then
            dateTxt = string.format("%02d.%02d.%02d", dt.day, dt.month, dt.year % 100)
        end
    end)
    pcall(function()
        local dm = tonumber(env.daytime)
        if dm then
            dm = math.floor(dm) % 1440
            timeTxt = string.format("%02d:%02d", math.floor(dm / 60), dm % 60)
        end
    end)
    if not timeTxt then
        pcall(function()
            local s = tostring(env:getDaytimeString())
            local h, m = s:match("(%d+):(%d+)")
            if h then timeTxt = string.format("%02d:%02d", tonumber(h), tonumber(m)) end
        end)
    end
    if not timeTxt then
        pcall(function()
            local dt = env.date
            if dt and dt.hour then timeTxt = string.format("%02d:%02d", dt.hour, dt.min or 0) end
        end)
    end
    return dateTxt, timeTxt
end

-- pseudo du joueur : nom du profil de carrière, sinon pseudo de la plateforme
local function playerName()
    local name
    pcall(function()
        local _, stored = g_careerProfile:getCharacter()
        if WRS_CareerProfile and WRS_CareerProfile.sanitizeName then stored = WRS_CareerProfile.sanitizeName(stored) end
        if type(stored) == "string" and stored ~= "" then name = stored end
    end)
    if not name then
        pcall(function()
            local n = Platform.getPlayerNickname()
            if type(n) == "string" and n ~= "" then name = n end
        end)
    end
    return name
end

local function drawTemperature(t, dec)
    local b = TOPBAR.temp
    local buf = topBuffer(b)
    do
        local n = t and (string.format("%.1f", t):gsub("%.", dec or ",")) or "--"
        local wn = glyphsInto(buf, b.x0, b.y0, D.topNum, n)
        local wu = glyphsInto(buf, b.x0, b.y0, D.topUnit, " °C")
        glyphsInto(buf, b.x0, b.y0, D.topNum, n, b.right - wn - wu, b.cy)
        glyphsInto(buf, b.x0, b.y0, D.topUnit, " °C", b.right - wu, b.cy + 0.5)
    end
    flush(buf, b.x0, b.y0)
end

local function drawStaticIcon(b, sprite)
    local buf = topBuffer(b)
    spriteInto(buf, b.x0, b.y0, sprite, b.cx, b.cy)
    flush(buf, b.x0, b.y0)
end

local function drawDateTime(dateTxt, timeTxt)
    local b = TOPBAR.date
    local buf = topBuffer(b)
    if dateTxt then glyphsInto(buf, b.x0, b.y0, D.date, dateTxt, b.x, b.cy1) end
    if timeTxt then glyphsInto(buf, b.x0, b.y0, D.date, timeTxt, b.x, b.cy2) end
    flush(buf, b.x0, b.y0)
end

-- découpe le pseudo pour qu'il tienne dans le bandeau (terminé par « … » si trop long)
local function fitName(name, maxW)
    if glyphsInto({ { {} } }, 0, 0, D.name, name) <= maxW then return name end
    local chars = {}
    for ch in name:gmatch("[%z\1-\127\194-\244][\128-\191]*") do chars[#chars + 1] = ch end
    while #chars > 1 do
        chars[#chars] = nil
        local s = table.concat(chars) .. "…"
        if glyphsInto({ { {} } }, 0, 0, D.name, s) <= maxW then return s end
    end
    return "…"
end

local function drawPlayerName(name)
    local b = TOPBAR.name
    local buf = topBuffer(b)
    if name then glyphsInto(buf, b.x0, b.y0, D.name, fitName(name, b.maxW), b.x, b.cy) end
    flush(buf, b.x0, b.y0)
end

local function values(fn)
    if type(fn) ~= "function" then return nil end
    local ok, v = pcall(fn)
    if not ok then
        if not S.valErr then S.valErr = true; log("ERREUR valeurs : " .. tostring(v)) end
        return nil
    end
    return v
end

-- Pente (avant/arrière) et dévers (latéral) de la machine, en degrés (signés).
local function inclinometer(root)
    local pitch, roll = 0, 0
    pcall(function()
        local f = Actor.getForwardVector(root.vehicleBody)
        local u = Actor.getUpVector(root.vehicleBody)
        pitch = math.deg(math.asin(math.max(-1, math.min(1, f.z))))
        local rx, ry, rz = f.y * u.z - f.z * u.y, f.z * u.x - f.x * u.z, f.x * u.y - f.y * u.x
        local rn = math.sqrt(rx * rx + ry * ry + rz * rz)
        if rn > 0 then roll = math.deg(math.asin(math.max(-1, math.min(1, rz / rn)))) end
    end)
    return pitch, roll
end

-- Niveau automatique de lame (mod facultatif « bladelevel ») : actif d'après son état texte.
local function autoBladeActive()
    if not Console or type(Console.bladelevel) ~= "function" then return false end
    local ok, status = pcall(Console.bladelevel)
    if not ok or type(status) ~= "string" then return false end
    local text = status:lower()
    if text:find("is off", 1, true) or text:find("stopped", 1, true)
        or text:find("requires", 1, true) or text:find("disabled", 1, true)
        or text:find("inactive", 1, true) or text:find("not active", 1, true) then return false end
    return text:find("target %d+ cm") ~= nil or text:find("is on", 1, true) ~= nil
        or text:find("enabled", 1, true) ~= nil or text:find("is active", 1, true) ~= nil
end

local function redraw(force)
    local sig = S.rec.sig
    local function ring(key, on, f, ccw, sprite)
        local s = on and string.format("%.3f|%s|%s", f or 0, tostring(ccw), tostring(sprite)) or "-"
        if force or sig[key] ~= s then sig[key] = s; drawRing(RINGS[key], f, ccw, sprite, on) end
    end
    local function txt(key, on, t)
        t = on and t or ""
        if force or sig["t_" .. key] ~= t then sig["t_" .. key] = t; drawText(TEXTS[key], t) end
    end
    -- sans treuil ou sans fraise : jauges à 0
    local fr = true
    pcall(function() fr = tostring(g_l10n:getLanguage()):lower():sub(1, 2) == "fr" end)
    local w = values(PEC_getWinchDash) or {
        effort = 0, effortText = "0 %", cable = 0, cableText = "0 m", turns = 0, turnsMax = 14,
        mode = "A", hours = fr and "0,0 h" or "0.0 h",
    }
    local n = w.turns or 0
    ring("effort", true, w.effort, false, nil)
    ring("cable", true, w.cable, false, "cable")
    ring("turns", true, math.min(math.abs(n), w.turnsMax) / w.turnsMax, n < 0, n < 0 and "left" or "right")
    txt("hours", true, w.hours)
    txt("mode", true, w.mode)
    txt("effort", true, w.effortText)
    txt("cable", true, w.cableText)
    txt("turns", true, string.format("%d / %d", n, w.turnsMax))
    local t = values(PEC_getTillerDash) or {
        prof = 0, profText = "0 %", rot = 0, rotText = "0 %", gav = 0, gavText = "0 %",
        chamber = 0, chamberText = "0 %", artLocked = false, art = 0, artLeft = false, artText = "0 cm",
    }
    ring("prof", true, t.prof, false, "prof")
    ring("rot", true, t.rot, false, "rot")
    ring("gav", true, t.gav, false, "gav")
    ring("art", true, t.art, t.artLeft, t.artLocked and "artLock" or "artFree")
    ring("chamber", true, t.chamber, false, "chamber")
    txt("prof", true, t.profText)
    txt("rot", true, t.rotText)
    txt("gav", true, t.gavText)
    txt("art", true, t.artText)
    txt("chamber", true, t.chamberText)
    local tillerDown = t.lowered == true
    local tillerChanged = force or sig.tillerDown ~= tillerDown
    if tillerChanged then sig.tillerDown = tillerDown; drawTillerStatus(tillerDown) end
    if force or not S.bladePoll or S.bladePoll >= 0.5 then
        S.cachedBlade = autoBladeActive(); S.bladePoll = 0
    end
    local bladeOn = S.cachedBlade == true
    if force or sig.bladeOn ~= bladeOn then sig.bladeOn = bladeOn; drawBladeStatus(bladeOn) end
    for _, side in ipairs({ "left", "right" }) do
        local down = (side == "left" and t.flapLeft or side == "right" and t.flapRight) == true
        local key = "flap_" .. side
        if tillerChanged or sig[key] ~= down then sig[key] = down; drawFlap(side, down, tillerDown) end
    end
    -- gyrophares
    local on = false
    pcall(function()
        local lc = VehicleLightComponent and S.root:getComponentOfType(VehicleLightComponent)
        on = lc ~= nil and lc:getBeaconLightOn() == true
    end)
    local lights, work, work2, work3 = false, false, false, false
    local turnL, turnR = false, false
    pcall(function()
        local lc = VehicleLightComponent and S.root:getComponentOfType(VehicleLightComponent)
        if not lc then return end
        lights = (lc:getHeadlightsState() or 0) > 0
        -- clignotants : 1 = gauche, 2 = droite, 3 = warnings ; allumés au rythme du jeu
        local ts = lc:getTurnLightsState() or 0
        local pulse = rawget(lc, "_blinkPulse")
        if type(pulse) ~= "boolean" then pulse = ((S.blinkT or 0) % 1) < 0.5 end
        if pulse then
            turnL = ts == 1 or ts == 3
            turnR = ts == 2 or ts == 3
        end
        -- phares de travail 1, 2 et 3 (lumières personnalisées « Vehicle_WorkLight1 / 2 / 3 »)
        for _, cl in ipairs(rawget(lc, "_customLights") or {}) do
            if cl.inputKey == "Vehicle_WorkLight1" or cl.name == "WorkLight1" then work = cl.state == true end
            if cl.inputKey == "Vehicle_WorkLight2" or cl.name == "WorkLight2" then work2 = cl.state == true end
            if cl.inputKey == "Vehicle_WorkLight3" or cl.name == "WorkLight3" then work3 = cl.state == true end
        end
    end)
    if force or sig.beacon ~= on then sig.beacon = on; drawBeacon(on) end
    if force or sig.lights ~= lights then sig.lights = lights; drawIcon(POSICON, D.sprites.posLights, lights) end
    if force or sig.work ~= work then sig.work = work; drawIcon(HBICON, D.sprites.highBeam, work) end
    local mk = tostring(on) .. tostring(lights) .. tostring(work) .. tostring(work2) .. tostring(turnL) .. tostring(turnR)
    if force or sig.mlights ~= mk then sig.mlights = mk; drawMachineLights(on, lights, work, work2, turnL, turnR) end
    if tillerChanged or sig.work3 ~= work3 then sig.work3 = work3; drawWork3(work3, tillerDown) end
    if force or sig.arrowL ~= turnL then sig.arrowL = turnL; drawTurnArrow("left", turnL) end
    if force or sig.arrowR ~= turnR then sig.arrowR = turnR; drawTurnArrow("right", turnR) end
    -- carburant (même valeur que la jauge du jeu)
    local fuel = 0
    pcall(function()
        local ft = FuelTankComponent and S.root:getComponentOfType(FuelTankComponent)
        if ft then fuel = math.max(0, math.min(1, ft:getFuelRatio() or 0)) end
    end)
    local fk = math.floor(fuel * 200 + 0.5)
    if force or sig.fuel ~= fk then sig.fuel = fk; drawFuel(fk / 200) end
    -- compte-tours : régime du moteur
    local rpm = 0
    pcall(function()
        local motor = VehicleMotorComponent and S.root:getComponentOfType(VehicleMotorComponent)
        if motor then rpm = motor:getEngineRpm() or 0 end
    end)
    local na = tachAngle(rpm / 100)
    local prev = sig.tachA
    if force or not prev then
        sig.tachA = na
        drawTachSector(TACHO.start, tachAngle(TACHO.maxV) + 3, na)
    elseif math.abs(na - prev) >= 0.6 then
        sig.tachA = na
        drawTachSector(math.min(prev, na) - 2.5, math.max(prev, na) + 2.5, na)
    end
    -- centre du compte-tours
    local m = values(PEC_getMachineDash) or { hours = 0, km = 0, kmh = 0, parked = false, neutral = true, dec = "," }
    local km = string.format("%.1f|%.1f|%d", m.hours, m.km, math.floor(m.kmh + 0.5))
    if force or sig.tach ~= km then sig.tach = km; drawTachCenter(m) end
    local ic = tostring(m.parked) .. tostring(m.neutral)
    if force or sig.ticons ~= ic then sig.ticons = ic; drawTachIcons(m.parked, m.neutral) end
    -- inclinomètre (redessiné quand l'angle arrondi change)
    local p, r = inclinometer(S.root)
    local ip, ir = math.floor(p + 0.5), math.floor(r + 0.5)
    local k = ir .. "|" .. ip
    if force or sig.incl ~= k then sig.incl = k; drawInclinometer(ir, ip) end
    -- bandeau du haut
    if force then drawStaticIcon(TOPBAR.clock, D.sprites.clock); drawStaticIcon(TOPBAR.user, D.sprites.user) end
    local temp = S.cachedTemp
    if force or not S.tempPoll or S.tempPoll >= 2 then
        temp = currentTemperature(); S.cachedTemp = temp; S.tempPoll = 0
    end
    local tk = temp and string.format("%.1f", temp) or "-"
    if force or sig.temp ~= tk then sig.temp = tk; drawTemperature(temp, m.dec) end
    local dateTxt, timeTxt = currentDateTime()
    local dk = tostring(dateTxt) .. "|" .. tostring(timeTxt)
    if force or sig.date ~= dk then sig.date = dk; drawDateTime(dateTxt, timeTxt) end
    local pn = playerName()
    if force or sig.pname ~= (pn or "") then sig.pname = pn or ""; drawPlayerName(pn) end
end

-- ---------- Boucle ----------
-- Une texture par cabine : si on remonte dans une machine, on réutilise la sienne.
local CABS = {}

local function applyTexture()
    local ok, err = pcall(MaterialInstanceDynamic.setTexture, S.mid, PARAM, S.rt)
    if not ok and not S.applyErr then S.applyErr = true; log("ERREUR affichage : " .. tostring(err)) end
end

-- ===== Caméra de recul =====
-- Une caméra native du moteur (une seule pour toute la partie) est attachée à la machine, à
-- l'emplacement de sa caméra de recul modélisée. Marche avant : son image s'affiche dans une
-- vignette posée sur la case en haut à droite de l'écran de bord. Marche arrière (pompe
-- hydraulique vers l'arrière) : elle remplace tout l'écran de bord, et y reste à l'arrêt
-- jusqu'à ce que la machine reparte en avant. Hors d'une Prinoth, elle est en pause.
-- Messages d'erreur : lignes « RECUL » dans log.txt.
local REAR_CAMERA = true
local REAR_INSET = true
local REAR, REAR_FAILED = {}, false
-- Position de la vraie caméra modélisée sur chaque machine (exports FModel des modèles 3D,
-- repère de la machine en m : x vers l'avant, y vers la droite, z vers le haut), 3 cm
-- derrière son objectif pour ne pas filmer son boîtier. Sans treuil : petit boîtier à objectif
-- rond (4 x 2 x 2 cm, avec son câble) sous la barre arrière du toit de la cabine, côté droit,
-- objectif tourné droit vers l'arrière. Avec treuil : boîtier à objectif rond
-- sous le haut de l'arceau du treuil, au centre (objectif tourné de 5° vers le bas).
-- pitch : inclinaison de l'objectif modélisé (°, négatif = vers le bas).
-- fovFull : angle de champ en plein écran (marche arrière) ; fovInset : angle de champ dans
-- la vignette en haut à droite (marche avant). En degrés, sur la largeur de l'image ; en
-- plein écran, l'écran en hauteur n'en montre que la partie centrale (environ 60 %).
-- Valeurs réglées en jeu pour chaque machine.
local CAM_POSE = {
    husky = { x = 0.140, y = 0.2886, z = 2.427, pitch = 0, fovFull = 120, fovInset = 95 },
    bison = { x = 0.640, y = 0.2886, z = 2.627, pitch = 0, fovFull = 120, fovInset = 90 },
    bisonWinch = { x = -0.996, y = 0, z = 2.543, pitch = -5, fovFull = 145, fovInset = 125 },
    leitwolf = { x = 1.103, y = 0.2286, z = 2.595, pitch = 0, fovFull = 105, fovInset = 80 },
    leitwolfWinch = { x = -0.546, y = 0, z = 2.663, pitch = -5, fovFull = 130, fovInset = 100 },
}
local INSET_W, INSET_H = 640, 504      -- texture de la vignette (rectangle de 87,5 x 68,9 mm)
local PLANE = "/Engine/BasicShapes/Plane.Plane"
local DISPLAY_MAT = "/WRS3_Core/03_Vehicles/SnowCats/Prinoth/Shared/Materials/MI_Prinoth_Display.MI_Prinoth_Display"
-- Vignette dans le repère de la cabine (m, °), calculée depuis le modèle 3D des cabines
-- (exports FModel) : l'écran de bord est un quadrilatère de 176,5 x 280,4 mm dont on
-- connaît les coins et les coordonnées de texture. La case en haut à droite du fond
-- (pixels 515-824 x 61-309 de la texture) y est posée 3 mm devant la dalle. X du plan =
-- droite de l'image, Y = bas de l'image. Bison X et Leitwolf : même écran ; Husky :
-- même écran décalé de 50,6 cm vers la gauche.
local INSET_POSE = {
    bison = { x = 0.1007, y = 0.5858, z = 0.9397 },
    leitwolf = { x = 0.1007, y = 0.5858, z = 0.9397 },
    husky = { x = 0.1007, y = 0.0794, z = 0.9397 },
}
local INSET = { roll = 69.73, pitch = -5.28, yaw = 138.11, w = 0.0875, h = 0.0689 }
local function insetPose(root)
    local n = nameOf(root) or ""
    return INSET_POSE[n:find("husky", 1, true) and "husky" or (n:find("leitwolf", 1, true) and "leitwolf" or "bison")]
end
local function rlog(s) log("RECUL " .. s) end
local INSETS = {}   -- vignette de chaque cabine (gardée, cachée quand inutile)
local function destroyObj(o)
    if not o then return true end
    local ok = pcall(Object.destroy, o)
    if not ok and type(o) == "table" and o.id then ok = pcall(Object.destroy, o.id) end
    return ok
end
-- la machine a-t-elle un treuil (sur elle ou sur une machine attelée) ?
local function hasWinch(root)
    local found = false
    pcall(function()
        if not RopeWinchComponent then return end
        if root:getComponentOfType(RopeWinchComponent) then found = true; return end
        for _, v in ipairs(g_vehicleManager:getRegisteredVehicles()) do
            if valid(v) and v:getParentVehicle() == root and v:getComponentOfType(RopeWinchComponent) then
                found = true; return
            end
        end
    end)
    return found
end
local function camPose(root)
    local n = nameOf(root) or ""
    local key = n:find("husky", 1, true) and "husky" or (n:find("leitwolf", 1, true) and "leitwolf" or "bison")
    if key ~= "husky" and hasWinch(root) then key = key .. "Winch" end
    return CAM_POSE[key]
end
-- Position et orientation fixées à la machine : la caméra suit le tangage et le dévers
-- (axes de la caméra calculés dans le repère de la dameuse, puis convertis en angles).
local function rearPose(root)
    local cp = REAR.pose or CAM_POSE.bison
    local b = root.vehicleBody
    local o, f, u, r = Actor.getLocation(b), Actor.getForwardVector(b), Actor.getUpVector(b), Actor.getRightVector(b)
    local pos = Vector3:new(o.x + f.x * cp.x + r.x * cp.y + u.x * cp.z, o.y + f.y * cp.x + r.y * cp.y + u.y * cp.z,
        o.z + f.z * cp.x + r.z * cp.y + u.z * cp.z)
    local a = math.rad(-cp.pitch)
    local c, s = math.cos(a), math.sin(a)
    -- X : vers l'arrière et vers le bas ; Y : droite de l'image (= gauche de la machine)
    local X = { -f.x * c - u.x * s, -f.y * c - u.y * s, -f.z * c - u.z * s }
    local Y = { -r.x, -r.y, -r.z }
    local Z = { X[2] * Y[3] - X[3] * Y[2], X[3] * Y[1] - X[1] * Y[3], X[1] * Y[2] - X[2] * Y[1] }
    local yaw = math.atan2(X[2], X[1])
    local pitch = math.atan2(X[3], math.sqrt(X[1] * X[1] + X[2] * X[2]))
    local sy, cy = -math.sin(yaw), math.cos(yaw)
    local roll = math.atan2(Z[1] * sy + Z[2] * cy, Y[1] * sy + Y[2] * cy)
    return pos, Vector3:new(math.deg(roll), math.deg(pitch), math.deg(yaw))
end

-- ---- vignette (plan posé sur l'écran de bord) ----
local function placeInset(root)
    local a, p = REAR.anchor, REAR.plane
    if not (a and p) then return end
    local at = insetPose(root)
    pcall(SceneComponent.setRelativeLocation, a, Vector3:new(at.x, at.y, at.z))
    pcall(SceneComponent.setRelativeRotation, a, Vector3:new(INSET.roll, INSET.pitch, INSET.yaw))
    pcall(SceneComponent.setRelativeScale, p, Vector3:new(INSET.w, INSET.h, 1))
end
local function showInset(on)
    if REAR.plane and REAR.insetOn ~= on then
        REAR.insetOn = on
        local ok, e = pcall(SceneComponent.setVisibility, REAR.plane, on)
        if not ok and not REAR.visErr then REAR.visErr = true; rlog("setVisibility -> " .. tostring(e)) end
    end
end
local function makeInset(root, tex)
    local cab = Actor.getSceneComponent(root.vehicleBody, "SK_Cab")
    if not cab then rlog("cabine introuvable"); return end
    local okA, anchor = pcall(Actor.createSceneComponent, root.vehicleBody, "PEC_RearInsetAnchor", cab)
    local okP, plane = pcall(Actor.createStaticMeshComponent, root.vehicleBody, "PEC_RearInset", okA and anchor or cab)
    if not (okA and anchor and okP and plane) then rlog("vignette : création impossible"); return end
    StaticMeshComponent.setStaticMesh(plane, PLANE)
    pcall(SceneComponent.setCollisionEnabled, plane, false)
    PrimitiveComponent.setMaterial(plane, DISPLAY_MAT, 0)
    local mid = PrimitiveComponent.createMaterialInstanceDynamic(plane, 0)
    -- sans ce réglage, le matériau de l'écran reste éteint (image noire)
    local okE, eE = pcall(MaterialInstanceDynamic.setScalar, mid, "EmissiveStrength", 1.0)
    if not okE then rlog("EmissiveStrength -> " .. tostring(eE)) end
    local okT, eT = pcall(MaterialInstanceDynamic.setTexture, mid, PARAM, tex)
    if not okT then rlog("vignette : texture -> " .. tostring(eT)) end
    REAR.anchor, REAR.plane, REAR.insetMid = anchor, plane, mid
    placeInset(root)
end

-- ---- marche arrière ----
-- Même règle que le bip de recul du jeu : les dameuses (moteur hydraulique) reculent
-- quand la sortie de la pompe est négative. À l'arrêt (sortie nulle), on garde l'état
-- précédent : la caméra reste affichée après une marche arrière jusqu'à repartir en avant.
local function reversing(root)
    local out
    pcall(function()
        local mc = root.activeMovementComponent
        if mc and HydraulicMotorComponent and mc:isInstance(HydraulicMotorComponent) then
            out = mc:getPumpOutput()
        elseif mc then
            local g = mc:getCurrentGear()
            out = (g == -1) and -1 or ((type(g) == "number" and g > 0) and 1 or 0)
        end
    end)
    if type(out) ~= "number" then
        if not REAR.noPump then REAR.noPump = true; rlog("sens de marche illisible") end
        return REAR.full or false
    end
    if out < -0.01 then return true end
    if out > 0.01 then return false end
    return REAR.full or false
end

-- Une seule caméra pour toute la partie, créée à la première Prinoth puis déplacée de
-- machine en machine. Hors service, elle est mise en pause (plus de rendu).
local CAM = nil   -- { actor, comp }
local function camRunning(on)
    if not CAM then return end
    pcall(Actor.setActorTicksEnabled, CAM.actor, on)
    pcall(SceneComponent.setActive, CAM.comp, on)
    pcall(SceneComponent.setComponentTickEnabled, CAM.comp, on)
    pcall(Actor.setHiddenInGame, CAM.actor, not on)
end
local function camValid()
    if not CAM then return false end
    -- Object.isValid attend l'identifiant de l'objet : avec la table de l'acteur, il
    -- répondait « non valide » et une nouvelle caméra était créée à chaque reprise.
    local a = CAM.actor
    local ok, v = pcall(Object.isValid, type(a) == "table" and a.id or a)
    return not ok or v ~= false
end
local function rearStop()
    if REAR.full and S.mid and S.rt then applyTexture() end
    showInset(false)
    if CAM and REAR.comp then
        -- caméra en pause, sur une texture minuscule : elle ne coûte plus rien
        pcall(SceneCaptureComponent2D.createRenderTexture, CAM.comp, Vector2:new(8, 8))
        camRunning(false)
    end
    REAR = {}   -- la vignette reste attachée à sa cabine, cachée, réutilisée au retour
end
-- fin de partie : la caméra est détruite pour de bon
local function camDestroy()
    if not CAM then return end
    local a = CAM.actor
    CAM = nil
    if not destroyObj(a) then rlog("caméra non détruite") end
end
-- La caméra n'a qu'une texture : en créer une nouvelle détruit la précédente (relevé en
-- jeu). On la recrée donc à la taille voulue à chaque passage plein écran / vignette.
local function setTarget(full)
    local comp = REAR.comp
    -- sans vignette, la caméra rend dans une texture minuscule en marche avant (presque gratuit)
    local size = full and Vector2:new(1024, 1024) or (REAR_INSET and Vector2:new(INSET_W, INSET_H) or Vector2:new(8, 8))
    local ok, tex = pcall(SceneCaptureComponent2D.createRenderTexture, comp, size)
    if not (ok and tex) then rlog("createRenderTexture -> " .. tostring(tex)); return nil end
    local cp = REAR.pose or CAM_POSE.bison
    pcall(SceneCaptureComponent2D.setFieldOfView, comp, full and cp.fovFull or cp.fovInset)
    REAR.tex = tex
    return tex
end
local function rearStart(root)
    REAR.tried = true
    REAR.pose = camPose(root)
    if not camValid() then
        CAM = nil
        if not Actor.spawnNativeClass then rlog("spawnNativeClass absent"); return end
        local pos, rot = rearPose(root)
        local okA, act = pcall(Actor.spawnNativeClass, "/Script/Engine.SceneCapture2D", Transform:new(pos, rot))
        if not (okA and act) then rlog("spawnNativeClass -> " .. tostring(act)); return end
        local okC, comp = pcall(Actor.getSceneComponent, act, "NewSceneCaptureComponent2D")
        if not (okC and comp) then rlog("composant -> " .. tostring(comp)); destroyObj(act); return end
        CAM = { actor = act, comp = comp }
    end
    REAR.actor, REAR.comp = CAM.actor, CAM.comp
    camRunning(true)
    -- Caméra attachée à la machine : elle bouge avec elle dans la même image (placée à la
    -- main à chaque image, elle avait une image de retard et semblait avancer / reculer).
    local cp = REAR.pose
    local okAt, eAt = pcall(Actor.attachToActor, CAM.actor, root.vehicleBody)
    if okAt then
        local okL, eL = pcall(Actor.setRelativeLocation, CAM.actor, Vector3:new(cp.x, cp.y, cp.z))
        local okR, eR = pcall(Actor.setRelativeRotation, CAM.actor, Vector3:new(0, cp.pitch, 180))
        REAR.attached = okL and okR
        if not REAR.attached then rlog("position relative -> " .. tostring(eL) .. " / " .. tostring(eR)) end
    else
        rlog("attachToActor -> " .. tostring(eAt))
    end
    local texInset = setTarget(false)
    if not texInset then return end
    local ins = REAR_INSET and INSETS[S.mid]
    if ins then
        REAR.anchor, REAR.plane, REAR.insetMid = ins.anchor, ins.plane, ins.mid
        pcall(MaterialInstanceDynamic.setTexture, ins.mid, PARAM, texInset)
        placeInset(root)
    elseif REAR_INSET then
        local okV, eV = pcall(makeInset, root, texInset)
        if not okV then rlog("ERREUR vignette : " .. tostring(eV)) end
        if REAR.plane then INSETS[S.mid] = { anchor = REAR.anchor, plane = REAR.plane, mid = REAR.insetMid } end
    end
    REAR.full = false
    REAR.ok = true
end
-- true : l'écran de bord montre la caméra en plein écran (pas de jauges à dessiner)
local function rearUpdate(root, dt)
    if REAR_FAILED then return false end
    REAR.t = (REAR.t or 0) + dt
    if not REAR.tried then
        if REAR.t < 1 then return false end
        local ok, e = pcall(rearStart, root)
        if not ok then rlog("ERREUR " .. tostring(e)) end
        if not REAR.ok then REAR_FAILED = true; rearStop(); rlog("abandon"); return false end
    end
    if not REAR.ok then return false end
    local okP, pos, rot = false, nil, nil
    if not REAR.attached then okP, pos, rot = pcall(rearPose, root) end   -- secours : placée à chaque image
    if okP then
        local ok, e = pcall(Actor.setTransform, REAR.actor, Transform:new(pos, rot))
        if not ok and not REAR.tErr then REAR.tErr = true; rlog("setTransform -> " .. tostring(e)) end
    end
    local full = reversing(root)
    if full ~= REAR.full then
        REAR.full = full
        local tex = setTarget(full)
        if full then
            local ok6, e6 = pcall(MaterialInstanceDynamic.setTexture, S.mid, PARAM, tex)
            if not ok6 then rlog("plein écran -> " .. tostring(e6)) end
        else
            applyTexture()
            if REAR.insetMid and tex then pcall(MaterialInstanceDynamic.setTexture, REAR.insetMid, PARAM, tex) end
        end
    end
    showInset(not full)
    return full
end
-- ===== fin de la caméra de recul =====

local listener = {}
function listener:update(dt)
    if S.phase == "dead" or not dt or dt <= 0 then return end
    if S.phase == "closed" then
        if g_scenario ~= nil and g_scenario ~= S.closedScenario then S.phase = "off" else return end
    end
    local ok, err = pcall(function()
        local root = localVehicle()
        if not valid(root) or not isPrinoth(root) then
            if REAR_CAMERA and REAR.actor then rearStop() end
            return
        end
        S.root = root
        local mid = displayMaterial(root)
        if not mid then return end
        if S.mid ~= mid then
            if REAR_CAMERA then rearStop() end
            local rec = CABS[mid]
            if not rec then
                local rt = createTarget()
                if not rt then S.phase = "dead"; return end
                rec = { rt = rt, sig = {}, ready = false }
                CABS[mid] = rec
            end
            S.mid, S.rt, S.rec, S.acc, S.reapply = mid, rec.rt, rec, 0, 0
            S.root = root
            if rec.ready then
                applyTexture()
                redraw(true)
                S.phase = "live"
            else
                S.phase, S.initY = "init", 0
            end
        end
        if S.phase == "init" then
            if initStep() then
                redraw(true)
                applyTexture()
                S.rec.ready = true
                S.phase = "live"
            end
        elseif S.phase == "live" then
            if REAR_CAMERA and rearUpdate(root, dt) then return end
            S.acc = S.acc + dt
            S.tempPoll = (S.tempPoll or 0) + dt
            S.bladePoll = (S.bladePoll or 0) + dt
            S.blinkT = (S.blinkT or 0) + dt
            if S.acc >= UPDATE_PERIOD then
                S.acc = 0
                redraw(false)
            end
            -- au cas où le jeu remettrait l'image d'origine
            S.reapply = S.reapply + dt
            if S.reapply >= REAPPLY_PERIOD then S.reapply = 0; applyTexture() end
        end
    end)
    if not ok then log("ERREUR écran : " .. tostring(err)); S.phase = "dead" end
end

-- Les textures de rendu doivent être libérées avant la fermeture du niveau
-- (sinon Unreal plante en quittant : « World Leaks »).
local function shutdown()
    if REAR_CAMERA then rearStop(); camDestroy() end
    for _, rec in pairs(CABS) do
        if rec.rt then
            local okD = pcall(Object.destroy, rec.rt)
            if not okD and type(rec.rt) == "table" and rec.rt.id then pcall(Object.destroy, rec.rt.id) end
            rec.rt = nil
        end
    end
    CABS = {}
    INSETS = {}
    S.mid, S.rt, S.rec = nil, nil, nil
    S.phase, S.closedScenario = "closed", g_scenario
end
local function reopen()
    if S.phase == "closed" then S.phase = "off"; S.closedScenario = nil end
end
function listener:onBeginSession() reopen() end
function listener:onScenarioStarted() reopen() end
function listener:onMapCreated() reopen() end
function listener:onEndSession() shutdown() end
function listener:onEndPlay() shutdown() end
function listener:onScenarioDestroyed() shutdown() end
function listener:closeGame() shutdown() end

if not D then
    log("ERREUR : DashboardData.lua non chargé")
else
    EventManager.addModListener(listener)
end
