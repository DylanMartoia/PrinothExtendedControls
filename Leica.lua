-- Prinoth Extended Controls : tablette Leica iCON alpine (MCP80) dans la cabine des
-- Leitwolf et Bison X (+ versions W), avec deux antennes GNSS CGA100 sur le toit.
-- L'écran montre l'épaisseur de neige autour de la dameuse (moteur de neige du jeu),
-- l'épaisseur sous la lame et sous les chenilles, la pente et le dévers.
-- Façade, polices, icônes et motif des antennes : LeicaData.lua (généré).

local function log(s) print("[Prinoth EC Leica] " .. tostring(s)) end

local D = PEC_LEICA_DATA
local PLANE = "/Engine/BasicShapes/Plane.Plane"
local MAT = "/WRS3_Core/03_Vehicles/SnowCats/Prinoth/Shared/Materials/MI_Prinoth_Display.MI_Prinoth_Display"
-- Matériau du moteur avec transparence (masque) : coins arrondis du boîtier transparents.
local MAT_ALPHA = "/Engine/EngineMaterials/Widget3DPassThrough_Masked.Widget3DPassThrough_Masked"
-- Réglages par modèle (réglés en jeu) : tablette dans le repère de la cabine (m, degrés)
-- et antenne gauche dans le repère de la machine (m). Les versions W (treuil) ont la
-- même cabine et la même carrosserie.
local MODELS = {
    leitwolf = {
        pose = { x = 0.636, y = 0.005, z = 0.271, roll = 0, pitch = 51.3, yaw = 0 },
        ant = { fwd = 1.179, right = -0.928, up = 2.620, armYaw = 180, arm = 0.12, mast = 0.18 },
    },
    -- Bison X et Bison X W (même cabine)
    bison = {
        pose = { x = 0.546, y = 0.005, z = 0.271, roll = 0, pitch = 51.3, yaw = 0 },
        ant = { fwd = 0.700, right = -0.935, up = 2.611, armYaw = 180, arm = 0.12, mast = 0.18 },
    },
}
local TABLET_W, TABLET_H = 0.262, 0.167   -- MCP80 : 262 x 167 mm, écran 8" de 174 x 106 mm
local POSE = { x = 0, y = 0, z = 0, roll = 0, pitch = 51.3, yaw = 0, w = TABLET_W, h = TABLET_H }

local QUERY_PERIOD = 0.5     -- mesures de neige (s)
local REDRAW_PERIOD = 0.05   -- images enchaînées, mouvement compensé
-- CONTINUOUS = true : l'écran est renouvelé en continu, tranche par tranche (chaque tranche
-- calculée pour la position du moment). false : double tampon, image complète d'un coup.
local CONTINUOUS = true
local SWEEP_CHUNKS = 24               -- tranches par balayage (mode continu)
local DRAW_BANDS, BLIT_BANDS = 16, 12 -- morceaux du mode double tampon
local FRAME_BUDGET = 0.006            -- morceaux enchaînés tant qu'on reste sous ~6 ms
                                      -- par image du jeu (au moins un)
local BRIGHTNESS = 0.72               -- luminosité générale de la tablette (1 = maximum)
local CELL_M = 1
local BACK, FWD, SIDE = 19, 19, 22
local BLADE_M, TOOL_HALF_M = 3, 3

local W, H = D.w, D.h
local SX0, SY0, SX1, SY1 = D.screen[1], D.screen[2], D.screen[3], D.screen[4]
local SW, SH = SX1 - SX0, SY1 - SY0
-- Vue 3D : caméra derrière et au-dessus de la dameuse (mètres, repère machine).
local TOP_H = 46
local HOR = TOP_H + 16
local FOC = 250
local CAM_F, CAM_H = -18, 8.0
local EXAG = 1.8
-- Relief du terrain (sous la neige) : écart au plan de la machine, borné pour la vue.
local TERRAIN_EXAG, TERRAIN_MAX = 1.0, 7.0
local Z_NEAR, Z_FAR = 8, 50

local function fr()
    local ok, lang = pcall(function() return g_l10n and g_l10n:getLanguage() end)
    return not ok or lang == nil or tostring(lang):lower():sub(1, 2) == "fr"
end

-- ---------- Couleurs ----------
-- Le matériau de l'écran éclaircit les tons moyens et ternit les couleurs en jeu
-- (mesuré sur capture : sortie ~ entrée^0.72) : on compense avant l'écriture.
local GAMMA_FIX, SAT_FIX = 1.38, 1.18
local LUT, VEC = {}, {}
for i = 0, 255 do LUT[i] = math.floor(255 * BRIGHTNESS * (i / 255) ^ GAMMA_FIX + 0.5) end
local function vec(r, g, b, a)
    local l = 0.299 * r + 0.587 * g + 0.114 * b
    r, g, b = l + (r - l) * SAT_FIX, l + (g - l) * SAT_FIX, l + (b - l) * SAT_FIX
    r = r < 0 and 0 or (r > 255 and 255 or math.floor(r + 0.5))
    g = g < 0 and 0 or (g > 255 and 255 or math.floor(g + 0.5))
    b = b < 0 and 0 or (b > 255 and 255 or math.floor(b + 0.5))
    local key = r * 65536 + g * 256 + b
    if a == 0 then key = -1 end
    local v = VEC[key]
    if not v then
        if a == 0 then v = Vector4:new(0, 0, 0, 0) else v = Vector4:new(LUT[r], LUT[g], LUT[b], 255) end
        VEC[key] = v
    end
    return v
end

local DIGIT = {}
for i = 1, #D.alphabet do DIGIT[D.alphabet:byte(i)] = i - 1 end
local BEZ = {}
local function bezel(x, y)
    local row = BEZ[y]
    if not row then
        row = {}
        local s = D.rows[y + 1]
        local n = 0
        for i = 1, #s, 3 do
            local a, b, c = s:byte(i, i + 2)
            n = n + 1
            row[n] = (DIGIT[a] * 91 + DIGIT[b]) * 91 + DIGIT[c]
        end
        BEZ[y] = row
    end
    local v = row[x + 1]
    -- hors du boîtier arrondi (rayon 30 px) : transparent
    local a = 255
    local cx = x < 30 and 30 or (x > W - 31 and W - 30 or nil)
    local cy = y < 30 and 30 or (y > H - 31 and H - 30 or nil)
    if cx and cy then
        local dx, dy = x + 0.5 - cx, y + 0.5 - cy
        if dx * dx + dy * dy > 29.5 * 29.5 then a = 0 end
    end
    return math.floor(v / 4096) * 255 / 63, (math.floor(v / 64) % 64) * 255 / 63, (v % 64) * 255 / 63, a
end

-- Échelle de couleurs de l'épaisseur de neige (m).
local SCALE = {
    { 0.00, 80, 80, 86 }, { 0.05, 150, 20, 20 }, { 0.30, 230, 50, 30 }, { 0.55, 245, 160, 30 },
    { 0.75, 235, 225, 40 }, { 0.95, 60, 200, 70 }, { 1.25, 40, 200, 220 }, { 1.60, 40, 110, 230 }, { 2.20, 120, 60, 200 },
}
local function depthColor(d)
    if d <= SCALE[1][1] then return SCALE[1][2], SCALE[1][3], SCALE[1][4] end
    for i = 2, #SCALE do
        local b = SCALE[i]
        if d <= b[1] then
            local a = SCALE[i - 1]
            local t = (d - a[1]) / (b[1] - a[1])
            return a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t, a[4] + (b[4] - a[4]) * t
        end
    end
    local l = SCALE[#SCALE]
    return l[2], l[3], l[4]
end

-- ---------- Image de l'écran (tampon RGB) ----------
-- FR_ : relief 3D et barre du haut. Dameuse et textes posés sur le relief vont dans un
-- calque à part (couleur prémultipliée + opacité), mélangé au relief lors de l'envoi :
-- le relief peut ainsi être renouvelé par tranches sans effacer la dameuse.
local FR_, FG_, FB_ = {}, {}, {}
local OR_, OG_, OB_, OA_ = {}, {}, {}, {}
local ODIRTY, ODN = {}, 0
local TOP_N = TOP_H * SW            -- indices de la barre du haut (jamais sous le relief)
local function put(i, r, g, b)
    if i <= TOP_N then FR_[i], FG_[i], FB_[i] = r, g, b; return end
    if not OA_[i] then ODN = ODN + 1; ODIRTY[ODN] = i end
    OR_[i], OG_[i], OB_[i], OA_[i] = r, g, b, 1
end
local function clearOverlay()
    for n = 1, ODN do OA_[ODIRTY[n]] = nil end
    ODN = 0
end
local function px(x, y, r, g, b)
    if x < 0 or y < 0 or x >= SW or y >= SH then return end
    put(y * SW + x + 1, r, g, b)
end
local function fill(x0, y0, x1, y1, r, g, b)
    for y = math.max(0, y0), math.min(SH - 1, y1) do
        local base = y * SW + 1
        for x = math.max(0, x0), math.min(SW - 1, x1) do put(base + x, r, g, b) end
    end
end
local function blend(x, y, r, g, b, a)
    if x < 0 or y < 0 or x >= SW or y >= SH or a <= 0 then return end
    local i = y * SW + x + 1
    if i <= TOP_N then
        FR_[i] = FR_[i] + (r - FR_[i]) * a
        FG_[i] = FG_[i] + (g - FG_[i]) * a
        FB_[i] = FB_[i] + (b - FB_[i]) * a
        return
    end
    local oa = OA_[i]
    if not oa then
        ODN = ODN + 1; ODIRTY[ODN] = i
        OR_[i], OG_[i], OB_[i], OA_[i] = r * a, g * a, b * a, a
    else
        local k = 1 - a
        OR_[i], OG_[i], OB_[i], OA_[i] = OR_[i] * k + r * a, OG_[i] * k + g * a, OB_[i] * k + b * a, a + oa * k
    end
end

local function textWidth(set, text)
    local w = 0
    for ch in tostring(text):gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        local g = set.glyphs[ch]
        w = w + (g and g.adv or 4)
    end
    return w
end
local function text(set, str, x, cy, r, g, b, align)
    local w = textWidth(set, str)
    if align == "c" then x = x - w / 2 elseif align == "r" then x = x - w end
    local top = math.floor(cy - set.capmid + 0.5)
    for ch in tostring(str):gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        local gl = set.glyphs[ch]
        if gl then
            local gx = math.floor(x + gl.ox + 0.5)
            for gy = 0, gl.h - 1 do
                for gxx = 0, gl.w - 1 do
                    local a = gl.a:byte(gy * gl.w + gxx + 1) - 48
                    if a > 0 then blend(gx + gxx, top + gy, r, g, b, a / 9) end
                end
            end
            x = x + gl.adv
        else
            x = x + 4
        end
    end
end

-- ---------- Écriture dans la texture (image tournée d'un quart de tour) ----------
-- état de la tablette active (véhicule où se trouve le joueur)
local S = { phase = "off" }
local function writeRegion(x0, y0, w, h, getPix, rt)
    -- (x, y) de l'image droite -> (H-1-y, x) dans la texture
    local rows = {}
    for j = 1, w do
        local x = x0 + j - 1
        local row = {}
        for i = 1, h do
            row[i] = vec(getPix(x, y0 + h - i))
        end
        rows[j] = row
    end
    local ok, err = pcall(TextureRenderTarget.writeColors, rt or S.rt, rows, { offsetX = H - y0 - h, offsetY = x0 })
    if not ok and not S.wErr then S.wErr = true; log("ERREUR writeColors : " .. tostring(err)) end
end
-- Envoi de l'écran 3D : même résultat que writeRegion(..., screenPix), sans appel de
-- fonction par pixel et avec un cache des couleurs déjà converties.
local VEC_RAW = {}
local VEC_RAW_N = 0
local function writeScreen(x0, w, yFrom, yTo)
    local rows = {}
    local n = yTo - yFrom                    -- colonne écrite de bas en haut
    local fr, fg, fb, cache = FR_, FG_, FB_, VEC_RAW
    local oa_, or_, og_, ob_ = OA_, OR_, OG_, OB_
    for j = 1, w do
        local x = x0 + j - 1
        local row = {}
        local i = (yTo - 1) * SW + x + 1
        for k = 1, n do
            local r, g, b = fr[i] or 0, fg[i] or 0, fb[i] or 0
            local a = oa_[i]
            if a then
                local q = 1 - a
                r, g, b = or_[i] + r * q, og_[i] + g * q, ob_[i] + b * q
            end
            local key = math.floor(r) * 65536 + math.floor(g) * 256 + math.floor(b)
            local v = cache[key]
            if not v then
                v = vec(r, g, b)
                cache[key] = v
                VEC_RAW_N = VEC_RAW_N + 1
            end
            row[k] = v
            i = i - SW
        end
        rows[j] = row
    end
    if VEC_RAW_N > 200000 then VEC_RAW, VEC_RAW_N = {}, 0 end
    local ok, err = pcall(TextureRenderTarget.writeColors, S.back or S.rt, rows, { offsetX = H - SY0 - yTo, offsetY = SX0 + x0 })
    if not ok and not S.wErr then S.wErr = true; log("ERREUR writeColors : " .. tostring(err)) end
end

-- ---------- Dessin de l'écran ----------
local floor, max, min, sqrt = math.floor, math.max, math.min, math.sqrt

-- ---------- Relief du terrain ----------
-- La grille de neige ne donne que l'épaisseur de neige. L'altitude du sol (terrain seul,
-- sans la neige ni les véhicules) est relevée avec World.sampleGroundBelow, comme le fait
-- le jeu pour garder sa caméra au-dessus de la neige. Le terrain ne change pas : chaque
-- point (maillage de 1 m dans le monde) est relevé une seule fois, quelques dizaines par
-- image, puis gardé en mémoire.
local TERR = { z = {}, queue = {}, head = 1, tail = 0, count = 0, budget = 120 }
-- file d'attente avec compteurs explicites (l'opérateur # est indéfini sur une table
-- dont le début a été vidé : des points se perdaient et n'étaient jamais mesurés)
local function tpush(ix, iy)
    TERR.tail = TERR.tail + 1
    TERR.queue[TERR.tail] = { ix, iy }
end
local function terrainReady()
    if TERR.ok == nil then
        TERR.ok = type(World) == "table" and type(World.sampleGroundBelow) == "function"
            and ECollisionChannel ~= nil and ECollisionChannel.LandscapeOC ~= nil
        if TERR.ok then TERR.channels = { ECollisionChannel.LandscapeOC }
        else log("relief du terrain indisponible (World.sampleGroundBelow absent)") end
    end
    return TERR.ok
end
local function tkey(ix, iy) return ix * 131072 + iy end
-- altitude du terrain au point (x, y) du monde, nil si pas encore relevée
local function terrainAt(x, y)
    local fx, fy = floor(x), floor(y)
    local tx, ty = x - fx, y - fy
    local Z = TERR.z
    local z00, z10 = Z[tkey(fx, fy)], Z[tkey(fx + 1, fy)]
    local z01, z11 = Z[tkey(fx, fy + 1)], Z[tkey(fx + 1, fy + 1)]
    if z00 == nil then Z[tkey(fx, fy)] = true; tpush(fx, fy) end
    if z10 == nil then Z[tkey(fx + 1, fy)] = true; tpush(fx + 1, fy) end
    if z01 == nil then Z[tkey(fx, fy + 1)] = true; tpush(fx, fy + 1) end
    if z11 == nil then Z[tkey(fx + 1, fy + 1)] = true; tpush(fx + 1, fy + 1) end
    -- moyenne pondérée des coins mesurés (un coin manqué ne fait pas un trou)
    local s, w = 0, 0
    if type(z00) == "number" then local k = (1 - tx) * (1 - ty); s, w = s + z00 * k, w + k end
    if type(z10) == "number" then local k = tx * (1 - ty); s, w = s + z10 * k, w + k end
    if type(z01) == "number" then local k = (1 - tx) * ty; s, w = s + z01 * k, w + k end
    if type(z11) == "number" then local k = tx * ty; s, w = s + z11 * k, w + k end
    if w < 0.05 then return nil end
    return s / w
end
-- relevés en attente, au plus TERR.budget par image, autour de l'altitude zRef
local function traceTerrain(zRef)
    if not TERR.ok then return end
    local q, Z = TERR.queue, TERR.z
    local n = 0
    while TERR.head <= TERR.tail and n < TERR.budget do
        local p = q[TERR.head]
        q[TERR.head] = nil
        TERR.head = TERR.head + 1
        n = n + 1
        local at = Vector3:new(p[1], p[2], zRef)
        local ok, hit = pcall(World.sampleGroundBelow, at, 150, 300, TERR.ignore, TERR.channels)
        if not ok and TERR.ignore == nil then
            -- liste d'acteurs à ignorer peut-être obligatoire : on passe une liste vide
            TERR.ignore = {}
            ok, hit = pcall(World.sampleGroundBelow, at, 150, 300, TERR.ignore, TERR.channels)
        end
        local z = ok and type(hit) == "table" and hit.z or nil
        Z[tkey(p[1], p[2])] = type(z) == "number" and z or false
        TERR.count = TERR.count + 1
        if not ok and not TERR.errLogged then
            TERR.errLogged = true
            log("ERREUR relief du terrain : " .. tostring(hit))
        end
    end
    if TERR.head > TERR.tail then TERR.queue, TERR.head, TERR.tail = {}, 1, 0 end
    -- mémoire bornée : on repart de zéro au-delà de 200 000 points (~ 200 km de trajet)
    if TERR.count > 200000 then TERR.z, TERR.queue, TERR.head, TERR.tail, TERR.count = {}, {}, 1, 0, 0 end
end

-- Grille de neige préparée (hauteur exagérée et couleur ombrée par case).
local G = {}
local function prepareGrid(res)
    G.h = nil
    if not res or type(res.heightsM) ~= "table" then return end
    local F, C, hs = res.forwardTileCount, res.sideTileCount, res.heightsM
    if not F or not C or F < 3 or C < 3 then return end
    local gh, gr, gg, gb, gd = {}, {}, {}, {}, {}
    -- relief du terrain de chaque case : écart au plan de la machine (repère de la mesure)
    local rel = {}
    local o, fw, rt, up = res.pecLoc, res.pecFwd, res.pecRight, res.pecUp
    if fw and not rt then rt = { x = -fw.y, y = fw.x } end
    if o and fw and terrainReady() then
        -- altitude du sol de chaque case (les cases manquantes sont mises en attente)
        local zs, xs, ys = {}, {}, {}
        for r = 0, F - 1 do
            local df = (r - BACK) * CELL_M
            for c = 0, C - 1 do
                local ds = (c - SIDE) * CELL_M
                local i = r * C + c + 1
                local x = o.x + fw.x * df + rt.x * ds
                local y = o.y + fw.y * df + rt.y * ds
                xs[i], ys[i], zs[i] = x, y, terrainAt(x, y)
            end
        end
        -- Référence : le plan du sol juste sous la machine (~12 m x 6 m), prolongé sur toute
        -- la vue. Les pentes, falaises et descentes autour gardent leur vraie forme par
        -- rapport au sol sur lequel roule la machine, et un talus voisin ne fausse pas ce
        -- plan. La dameuse dessinée est inclinée par rapport à ce même plan.
        local n, sf, ss, sz, sff, sss, sfs, sfz, ssz = 0, 0, 0, 0, 0, 0, 0, 0, 0
        for r = BACK - 6, BACK + 6 do
            for c = SIDE - 3, SIDE + 3 do
                local zt = (r >= 0 and r < F and c >= 0 and c < C) and zs[r * C + c + 1]
                if zt then
                    local df, ds = (r - BACK) * CELL_M, (c - SIDE) * CELL_M
                    n, sf, ss, sz = n + 1, sf + df, ss + ds, sz + zt
                    sff, sss, sfs = sff + df * df, sss + ds * ds, sfs + df * ds
                    sfz, ssz = sfz + df * zt, ssz + ds * zt
                end
            end
        end
        if n >= 12 then
            local mf, ms_, mz = sf / n, ss / n, sz / n
            local cff, css, cfs = sff / n - mf * mf, sss / n - ms_ * ms_, sfs / n - mf * ms_
            local cfz, csz = sfz / n - mf * mz, ssz / n - ms_ * mz
            local det = cff * css - cfs * cfs
            if math.abs(det) > 1e-6 then
                local b = (cfz * css - csz * cfs) / det
                local c = (csz * cff - cfz * cfs) / det
                local a = mz - b * mf - c * ms_
                G.slopeF, G.slopeS = b, c
                G.slopeQ, G.slopeR = { x = fw.x, y = fw.y }, { x = rt.x, y = rt.y }
                for r = 0, F - 1 do
                    local df = (r - BACK) * CELL_M
                    -- derrière la machine, le relief s'efface sur 8 m : en descente, le haut
                    -- de la pente derrière formait un mur entre la caméra et la dameuse
                    local k = df >= -2 and 1 or max(0, 1 + (df + 2) / 6)
                    for cc = 0, C - 1 do
                        local i = r * C + cc + 1
                        local zt = zs[i]
                        if zt then
                            rel[i] = (zt - (a + b * df + c * (cc - SIDE) * CELL_M)) * TERRAIN_EXAG * k
                        end
                    end
                end
            end
        end
        -- cases sans mesure (relevé en attente ou manqué) : comblées par leurs voisines,
        -- sinon elles retombaient à 0 et formaient des pointes au milieu des pentes
        local missing = 0
        for _ = 1, 4 do
            local fill = {}
            missing = 0
            for r = 0, F - 1 do
                for c = 0, C - 1 do
                    local i = r * C + c + 1
                    if rel[i] == nil then
                        local s, n = 0, 0
                        if r > 0 and rel[i - C] then s = s + rel[i - C]; n = n + 1 end
                        if r < F - 1 and rel[i + C] then s = s + rel[i + C]; n = n + 1 end
                        if c > 0 and rel[i - 1] then s = s + rel[i - 1]; n = n + 1 end
                        if c < C - 1 and rel[i + 1] then s = s + rel[i + 1]; n = n + 1 end
                        if n > 0 then fill[i] = s / n else missing = missing + 1 end
                    end
                end
            end
            for i, v in pairs(fill) do rel[i] = v end
            if missing == 0 then break end
        end
        -- lissage léger, puis écrêtage progressif (pas de plateau à bord vif)
        local sm = {}
        for r = 0, F - 1 do
            for c = 0, C - 1 do
                local s, n = 0, 0
                for dr = -1, 1 do
                    for dc = -1, 1 do
                        local rr, cc = r + dr, c + dc
                        if rr >= 0 and rr < F and cc >= 0 and cc < C then
                            local v = rel[rr * C + cc + 1]
                            if v then
                                local w = (dr == 0 and dc == 0) and 4 or ((dr == 0 or dc == 0) and 2 or 1)
                                s, n = s + v * w, n + w
                            end
                        end
                    end
                end
                if n > 0 then
                    local v = s / n
                    local a = v / TERRAIN_MAX
                    local e2 = math.exp(2 * a)
                    sm[r * C + c + 1] = TERRAIN_MAX * (e2 - 1) / (e2 + 1)
                end
            end
        end
        rel = sm
    end
    -- Forme de la neige à l'écran : épaisseur lissée sur les cases voisines et plafonnée
    -- en douceur. Au pied des rochers et dans les pentes, l'épaisseur mesurée varie de
    -- plusieurs mètres d'une case à l'autre, ce qui dessinait des pointes. Les couleurs et
    -- les valeurs affichées gardent l'épaisseur mesurée.
    -- Hors des pistes damées, le jeu renvoie l'épaisseur de neige point par point sur une
    -- surface très fine (poudreuse, rochers) : à 1 point par mètre, cela donne un damier /
    -- moiré de 0 à 4 m d'une case à l'autre (constaté sur relevés réels). On affiche donc
    -- l'épaisseur moyenne sur ~2 m (lissage gaussien), comme on supprime un moiré sur une
    -- image. Les épaisseurs sous la lame et les chenilles restent les valeurs mesurées.
    local KS = { [0] = 1, [1] = math.exp(-1 / 2.88), [2] = math.exp(-4 / 2.88) }
    local hsm = {}
    for r = 0, F - 1 do
        for c = 0, C - 1 do
            local s, n = 0, 0
            for dr = -2, 2 do
                local rr = r + dr
                if rr >= 0 and rr < F then
                    local wr = KS[dr < 0 and -dr or dr]
                    for dc = -2, 2 do
                        local cc = c + dc
                        if cc >= 0 and cc < C then
                            local v = hs[rr * C + cc + 1]
                            if v then
                                local w = wr * KS[dc < 0 and -dc or dc]
                                s, n = s + v * w, n + w
                            end
                        end
                    end
                end
            end
            hsm[r * C + c + 1] = n > 0 and s / n or 0
        end
    end
    local SNOW_SHAPE_MAX = 1.5
    local shape = {}
    for r = 0, F - 1 do
        for c = 0, C - 1 do
            local s, n = 0, 0
            for dr = -1, 1 do
                for dc = -1, 1 do
                    local rr, cc = r + dr, c + dc
                    if rr >= 0 and rr < F and cc >= 0 and cc < C then
                        local w = (dr == 0 and dc == 0) and 4 or ((dr == 0 or dc == 0) and 2 or 1)
                        s, n = s + hsm[rr * C + cc + 1] * w, n + w
                    end
                end
            end
            local a = (s / n) / SNOW_SHAPE_MAX
            local e2 = math.exp(2 * a)
            shape[r * C + c + 1] = SNOW_SHAPE_MAX * (e2 - 1) / (e2 + 1)
        end
    end
    local function hAt(r, c)
        r = r < 0 and 0 or (r > F - 1 and F - 1 or r)
        c = c < 0 and 0 or (c > C - 1 and C - 1 or c)
        local i = r * C + c + 1
        return shape[i] * EXAG + (rel[i] or 0)
    end
    -- lumière venant de l'avant droit, en hauteur
    local lx, ly, lz = 0.45, 0.35, 0.82
    for r = 0, F - 1 do
        for c = 0, C - 1 do
            local i = r * C + c + 1
            local d = hsm[i]
            local dF = (hAt(r + 1, c) - hAt(r - 1, c)) / (2 * CELL_M)
            local dS = (hAt(r, c + 1) - hAt(r, c - 1)) / (2 * CELL_M)
            local n = sqrt(dF * dF + dS * dS + 1)
            local dot = (-dF * lx - dS * ly + lz) / n
            local sh = 0.38 + 0.72 * (dot > 0 and dot or 0)
            local cr, cg, cb = depthColor(d)
            gh[i] = hAt(r, c)
            gd[i] = hs[i] or 0
            gr[i] = (cr * 0.88 + 200 * 0.12) * sh
            gg[i] = (cg * 0.88 + 204 * 0.12) * sh
            gb[i] = (cb * 0.88 + 210 * 0.12) * sh
        end
    end
    G.F, G.C, G.h, G.r, G.g, G.b, G.d = F, C, gh, gr, gg, gb, gd
    if not next(rel) then G.slopeF, G.slopeS, G.slopeQ, G.slopeR = nil, nil, nil, nil end
    G.qLoc, G.qFwd, G.qRight = res.pecLoc, res.pecFwd, res.pecRight
end

-- Hauteur et couleur (bilinéaires) à fwd m devant / side m à droite, nil hors grille.
-- Repère de la mesure de neige (horizontal) et mouvement de la machine depuis la mesure :
-- entre deux mesures, la vue suit la machine au lieu d'attendre la mesure suivante.
local function motionFrom(root)
    local o, fw = G.qLoc, G.qFwd
    if not o or not fw then return nil end
    local okL, l = pcall(Actor.getLocation, root.vehicleBody)
    local okF, f = pcall(Actor.getForwardVector, root.vehicleBody)
    if not (okL and okF and l and f) then return nil end
    local qn, nn = sqrt(fw.x * fw.x + fw.y * fw.y), sqrt(f.x * f.x + f.y * f.y)
    if qn < 1e-3 or nn < 1e-3 then return nil end
    local qx, qy, nx, ny = fw.x / qn, fw.y / qn, f.x / nn, f.y / nn
    -- axe « droite » de la machine au moment de la mesure (sens donné par le jeu)
    local rx, ry = -qy, qx
    local rt = G.qRight
    if rt and (rt.x * rx + rt.y * ry) < 0 then rx, ry = qy, -qx end
    local dx, dy = l.x - o.x, l.y - o.y
    return { df = dx * qx + dy * qy, ds = dx * rx + dy * ry,
        c = nx * qx + ny * qy, s = nx * rx + ny * ry, qx = qx, qy = qy, rx = rx, ry = ry, ox = o.x, oy = o.y }
end
-- point de la vue actuelle (devant f, à droite s) -> repère de la mesure
local function toQuery(f, s)
    local m = G.mot
    if not m then return f, s end
    return m.df + f * m.c - s * m.s, m.ds + f * m.s + s * m.c
end

local function sampleGridQ(f, s)
    local gh = G.h
    if not gh then return nil end
    local F, C = G.F, G.C
    local fr_ = BACK + f / CELL_M
    local fc = SIDE + s / CELL_M
    if fr_ < 0 or fc < 0 or fr_ > F - 1 or fc > C - 1 then return nil end
    local r0, c0 = floor(fr_), floor(fc)
    local r1 = r0 < F - 1 and r0 + 1 or r0
    local c1 = c0 < C - 1 and c0 + 1 or c0
    local tr, tc = fr_ - r0, fc - c0
    local i00, i01, i10, i11 = r0 * C + c0 + 1, r0 * C + c1 + 1, r1 * C + c0 + 1, r1 * C + c1 + 1
    local w00, w01, w10, w11 = (1 - tr) * (1 - tc), (1 - tr) * tc, tr * (1 - tc), tr * tc
    local gr, gg, gb = G.r, G.g, G.b
    -- fondu sur les deux dernières cases du bord
    local e = min(fr_, fc, F - 1 - fr_, C - 1 - fc) / 2
    if e > 1 then e = 1 end
    return (gh[i00] * w00 + gh[i01] * w01 + gh[i10] * w10 + gh[i11] * w11) * e,
        gr[i00] * w00 + gr[i01] * w01 + gr[i10] * w10 + gr[i11] * w11,
        gg[i00] * w00 + gg[i01] * w01 + gg[i10] * w10 + gg[i11] * w11,
        gb[i00] * w00 + gb[i01] * w01 + gb[i10] * w10 + gb[i11] * w11, e,
        G.d[i00] * w00 + G.d[i01] * w01 + G.d[i10] * w10 + G.d[i11] * w11
end
local function sampleGrid(f, s)
    return sampleGridQ(toQuery(f, s))
end

-- épaisseur moyenne de neige (m) sur un rectangle du repère machine
local function areaDepth(f0, f1, sides)
    if not G.h then return nil end
    local sum, n = 0, 0
    for f = f0, f1, 0.5 do
        for _, s in ipairs(sides) do
            local h, _, _, _, _, d = sampleGrid(f, s)
            if h then sum = sum + d; n = n + 1 end
        end
    end
    return n > 0 and sum / n or nil
end
-- sous la lame
local function bladeDepth()
    local sides = {}
    for s = -TOOL_HALF_M, TOOL_HALF_M, 0.5 do sides[#sides + 1] = s end
    return areaDepth(BLADE_M - 0.25, BLADE_M + 0.25, sides)
end
-- sous les chenilles (gauche et droite)
local function tracksDepth()
    return areaDepth(-2.5, 2.5, { -2.1, -1.8, -1.5, 1.5, 1.8, 2.1 })
end

local function fmt(d, n)
    if not d then return "-" end
    local s = string.format("%." .. (n or 2) .. "f", d)
    if fr() then s = s:gsub("%.", ",") end
    return s
end

-- ciel et sol enneigé lointain (brume)
local SKY_TOP = { 118, 132, 150 }
local SKY_HOR = { 172, 178, 188 }
local SNOW = { 160, 166, 174 }
local function fog(z, r, g, b)
    local t = (z - 14) / 70
    if t <= 0 then return r, g, b end
    if t > 0.85 then t = 0.85 end
    return r + (SKY_HOR[1] - r) * t, g + (SKY_HOR[2] - g) * t, b + (SKY_HOR[3] - b) * t
end

-- Une colonne de la vue 3D (algorithme « voxel » : du plus proche au plus loin).
local function renderColumn(x)
    local dx = (x + 0.5 - SW / 2) / FOC
    local ybuf = SH
    local z = Z_NEAR
    local m = G.mot
    local mc, ms, mdf, mds = 1, 0, 0, 0
    -- maillage aligné sur la machine (au moment de la mesure) mais calé sur le sol :
    -- il ne glisse pas quand la machine avance et ne saute pas à chaque mesure
    local of, os_ = 0, 0
    if m then
        mc, ms, mdf, mds = m.c, m.s, m.df, m.ds
        of, os_ = m.ox * m.qx + m.oy * m.qy, m.ox * m.rx + m.oy * m.ry
    end
    -- lignes franchies depuis le pas précédent (au lieu de tester un seul point, ce qui
    -- sautait ou épaississait les lignes au loin : lignes horizontales parasites)
    local pu
    local pxm = 1 / FOC
    while z < Z_FAR do
        local f0, s0 = CAM_F + z, z * dx
        local f, s = mdf + f0 * mc - s0 * ms, mds + f0 * ms + s0 * mc
        local h, r, g, b, e = sampleGridQ(f, s)
        if h then
            -- maillage triangulé de 2 m (lignes plus sombres), fixé au sol
            local wf, ws = f + of, s + os_
            -- lignes en travers (horizontales à l'écran) : franchissement entre deux pas
            local iu = floor(wf * 0.5)
            local line = pu ~= nil and iu ~= pu
            pu = iu
            -- lignes dans l'axe et diagonales : test du point, comme avant
            if not line then
                local lw = 0.45 * z * pxm + 0.012
                local v, w = (ws * 0.5) % 1, ((wf + ws) * 0.5) % 1
                line = v < lw or v > 1 - lw or w < lw * 1.4 or w > 1 - lw * 1.4
            end
            if line then
                -- quadrillage atténué au loin, où il devenait trop serré
                local fade = z < 20 and 1 or (z > 45 and 0.35 or 1 - 0.65 * (z - 20) / 25)
                local k = 1 - 0.24 * e * fade
                r, g, b = r * k, g * k, b * k
            end
            if e < 1 then
                r = SNOW[1] + (r - SNOW[1]) * e
                g = SNOW[2] + (g - SNOW[2]) * e
                b = SNOW[3] + (b - SNOW[3]) * e
            end
        else
            h, r, g, b = 0, SNOW[1], SNOW[2], SNOW[3]
        end
        local y = floor(HOR + (CAM_H - h) * FOC / z)
        if y < ybuf then
            r, g, b = fog(z, r, g, b)
            local y0 = y < TOP_H and TOP_H or y
            for yy = y0, ybuf - 1 do
                local i = yy * SW + x + 1
                FR_[i], FG_[i], FB_[i] = r, g, b
            end
            ybuf = y0
            if ybuf <= TOP_H then return end
        end
        z = z + max(0.06, z * 0.018)
    end
    -- sol plat lointain puis ciel
    for yy = ybuf - 1, TOP_H, -1 do
        local i = yy * SW + x + 1
        if yy > HOR then
            local zz = CAM_H * FOC / (yy - HOR + 0.5)
            FR_[i], FG_[i], FB_[i] = fog(zz, SNOW[1], SNOW[2], SNOW[3])
        else
            local t = (yy - TOP_H) / (HOR - TOP_H + 1)
            FR_[i] = SKY_TOP[1] + (SKY_HOR[1] - SKY_TOP[1]) * t
            FG_[i] = SKY_TOP[2] + (SKY_HOR[2] - SKY_TOP[2]) * t
            FB_[i] = SKY_TOP[3] + (SKY_HOR[3] - SKY_TOP[3]) * t
        end
    end
end

-- ---------- Polygones (dameuse) ----------
local function fillPoly(pts, r, g, b, a)
    local n = #pts
    local ymin, ymax = 1e9, -1e9
    for k = 1, n do
        local y = pts[k][2]
        if y < ymin then ymin = y end
        if y > ymax then ymax = y end
    end
    for y = max(TOP_H, floor(ymin)), min(SH - 1, floor(ymax)) do
        local yc = y + 0.5
        local xa, xb = 1e9, -1e9
        for k = 1, n do
            local p, q = pts[k], pts[k % n + 1]
            if (p[2] <= yc and q[2] > yc) or (q[2] <= yc and p[2] > yc) then
                local xi = p[1] + (yc - p[2]) * (q[1] - p[1]) / (q[2] - p[2])
                if xi < xa then xa = xi end
                if xi > xb then xb = xi end
            end
        end
        if xb >= xa then
            local x0, x1 = max(0, floor(xa + 0.5)), min(SW - 1, floor(xb - 0.5))
            for x = x0, x1 do
                if a then blend(x, y, r, g, b, a) else put(y * SW + x + 1, r, g, b) end
            end
        end
    end
end

local function line(x0, y0, x1, y1, r, g, b, a)
    local n = max(math.abs(x1 - x0), math.abs(y1 - y0))
    n = math.ceil(n)
    if n < 1 then n = 1 end
    for k = 0, n do
        local t = k / n
        local x, y = floor(x0 + (x1 - x0) * t + 0.5), floor(y0 + (y1 - y0) * t + 0.5)
        if y >= TOP_H then blend(x, y, r, g, b, a) end
    end
end

-- Inclinaison de la dameuse dessinée (tangage puis dévers, autour du sol sous elle)
local MROT = nil
local function proj(f, s, h)
    local m = MROT
    if m then
        local hh = h - m.hb
        local f1, h1 = f * m.cp - hh * m.sp, f * m.sp + hh * m.cp
        local s2, h2 = s * m.cr - h1 * m.sr, s * m.sr + h1 * m.cr
        f, s, h = f1, s2, h2 + m.hb
    end
    local z = f - CAM_F
    return { SW / 2 + s * FOC / z, HOR + (CAM_H - h) * FOC / z }
end

-- boîte (avant/arrière f0..f1, côtés s0..s1, hauteurs h0..h1), faces visibles seulement
local function box(f0, f1, s0, s1, h0, h1, r, g, b, backCol)
    local function face(p, k, col)
        local cr, cg, cb = (col or { r, g, b })[1], (col or { r, g, b })[2], (col or { r, g, b })[3]
        fillPoly(p, cr * k, cg * k, cb * k)
        for q = 1, #p do
            local a_, b_ = p[q], p[q % #p + 1]
            line(a_[1], a_[2], b_[1], b_[2], cr * k * 0.55, cg * k * 0.55, cb * k * 0.55, 0.7)
        end
    end
    if s0 > 0 then face({ proj(f0, s0, h0), proj(f1, s0, h0), proj(f1, s0, h1), proj(f0, s0, h1) }, 0.78) end
    if s1 < 0 then face({ proj(f0, s1, h0), proj(f1, s1, h0), proj(f1, s1, h1), proj(f0, s1, h1) }, 0.62) end
    face({ proj(f0, s0, h0), proj(f0, s1, h0), proj(f0, s1, h1), proj(f0, s0, h1) }, 0.9, backCol)
    if CAM_H > h1 then
        face({ proj(f0, s0, h1), proj(f0, s1, h1), proj(f1, s1, h1), proj(f1, s0, h1) }, 1.08)
    end
end

-- Inclinaison de la dameuse dessinée : attitude de la machine (la même mesure que
-- l'inclinomètre, vecteur « haut » de la machine) moins la pente du sol sous elle, les
-- deux mesurées le long des mêmes axes que le terrain affiché. En radians : tangage
-- positif = avant plus haut, dévers positif = côté droit de l'écran plus haut.
local function relativeTilt(root)
    local q, r = G.slopeQ, G.slopeR
    if not (G.slopeF and q and r) then return 0, 0 end
    local okU, u = pcall(Actor.getUpVector, root.vehicleBody)
    if not (okU and u and u.z and u.z > 0.2) then return 0, 0 end
    local qn, rn = sqrt(q.x * q.x + q.y * q.y), sqrt(r.x * r.x + r.y * r.y)
    if qn < 1e-3 or rn < 1e-3 then return 0, 0 end
    -- pente du plan de la machine dans une direction horizontale d : -(u . d) / u.z
    local mF = -(u.x * q.x + u.y * q.y) / qn / u.z
    local mS = -(u.x * r.x + u.y * r.y) / rn / u.z
    local lim = math.rad(25)
    local p = math.atan(mF) - math.atan(G.slopeF)
    local s = math.atan(mS) - math.atan(G.slopeS)
    p = p > lim and lim or (p < -lim and -lim or p)
    s = s > lim and lim or (s < -lim and -lim or s)
    return p, s
end

local function drawMachine(root)
    local hb = (sampleGrid(0, 0)) or 0
    local p, q = 0, 0
    if root then p, q = relativeTilt(root) end
    if math.abs(p) > 0.005 or math.abs(q) > 0.005 then
        MROT = { cp = math.cos(p), sp = math.sin(p), cr = math.cos(q), sr = math.sin(q), hb = hb }
    end
    -- ombre portée
    fillPoly({ proj(-4.8, -3.4, hb), proj(-4.8, 3.4, hb), proj(3.6, 3.2, hb), proj(3.6, -3.2, hb) }, 0, 0, 0, 0.28)
    box(2.8, 3.25, -2.9, 2.9, hb, hb + 1.25, 228, 230, 234)                         -- lame
    box(2.1, 2.8, -0.5, 0.5, hb + 0.35, hb + 0.75, 70, 72, 78)                       -- bras de lame
    box(-2.4, 2.2, -1.35, 1.35, hb + 0.5, hb + 1.5, 132, 136, 142)                     -- caisse
    box(-2.5, 2.5, -2.25, -1.35, hb, hb + 0.85, 44, 45, 50)                          -- chenilles
    box(-2.5, 2.5, 1.35, 2.25, hb, hb + 0.85, 44, 45, 50)
    box(-0.1, 2.0, -1.1, 1.1, hb + 1.5, hb + 2.8, 132, 136, 142, { 40, 52, 64 })       -- cabine (vitre arrière)
    box(-3.1, -2.4, -0.45, 0.45, hb + 0.35, hb + 0.7, 70, 72, 78)                    -- attelage
    box(-4.6, -3.1, -3.2, 3.2, hb + 0.05, hb + 0.7, 150, 153, 160)                   -- fraise
    box(-4.95, -4.6, -3.2, 3.2, hb, hb + 0.12, 225, 228, 232)                        -- finisseur
    MROT = nil
end

-- ---------- Interface ----------
local function panel(x0, y0, x1, y1, r, g, b, a)
    for y = y0, y1 do for x = x0, x1 do
        local corner = (x == x0 or x == x1) and (y == y0 or y == y1)
        if not corner then blend(x, y, r, g, b, a) end
    end end
end

-- icône pré-rendue (masque 0..9) centrée en (cx, cy)
local function icon(gl, cx, cy, r, g, b)
    if not gl then return end
    local x0, y0 = floor(cx - gl.w / 2 + 0.5), floor(cy - gl.h / 2 + 0.5)
    local a, w = gl.a, gl.w
    for gy = 0, gl.h - 1 do
        for gx = 0, w - 1 do
            local v = a:byte(gy * w + gx + 1) - 48
            if v > 0 then blend(x0 + gx, y0 + gy, r, g, b, v / 9) end
        end
    end
end

local function clampDeg(v)
    v = floor((v or 0) + 0.5)
    return v < -45 and -45 or (v > 45 and 45 or v)
end

-- Texte des cases lame / chenilles : blanc sur fond foncé, noir sur fond clair.
-- Luminance du fond telle qu'affichée sur l'écran (0..1). Le seuil donne le meilleur
-- contraste ; un petit écart évite que la couleur du texte clignote près du seuil.
local TEXT_DARK_L, TEXT_HYST = 0.24, 0.03
local tileWhite = {}
local function lum(r, g, b)
    return 0.2126 * (r / 255) ^ 2.2 + 0.7152 * (g / 255) ^ 2.2 + 0.0722 * (b / 255) ^ 2.2
end

local function drawTopBar(blade, tracks, pitch, roll)
    fill(0, 0, SW - 1, TOP_H - 1, 34, 36, 40)
    local tw = 120
    local cy = TOP_H / 2
    local function tile(x0, x1, d, ic, iw)
        -- couleur de la case = couleur de la carte pour cette épaisseur
        local cr, cg, cb = depthColor(d or 0)
        fill(x0, 0, x1, TOP_H - 2, cr, cg, cb)
        fill(x0, 0, x0 + iw, TOP_H - 2, cr * 0.72, cg * 0.72, cb * 0.72)
        -- valeur en blanc sur fond foncé, en noir sur fond clair
        local l = lum(cr, cg, cb)
        local white = tileWhite[x0]
        if white == nil then white = l < TEXT_DARK_L
        elseif white and l > TEXT_DARK_L + TEXT_HYST then white = false
        elseif not white and l < TEXT_DARK_L - TEXT_HYST then white = true end
        tileWhite[x0] = white
        local tr, tg, tb = 12, 24, 32
        if white then tr, tg, tb = 255, 255, 255 end
        icon(ic, x0 + iw / 2 + 0.5, cy - 1, 255, 255, 255)
        -- valeur + unité centrées dans la partie droite de la case
        local v = fmt(d)
        local wv, wu = textWidth(D.big, v), textWidth(D.small, " m")
        local x = (x0 + iw + 1 + x1) / 2 - (wv + wu) / 2
        text(D.big, v, x, cy, tr, tg, tb)
        text(D.small, " m", x + wv, cy + 6, tr, tg, tb)
    end
    tile(0, tw - 1, blade, D.icons.blade, 34)
    tile(SW - tw, SW - 1, tracks, D.icons.tracks, 38)
    -- inclinaison (dameuse de profil) et dévers (dameuse de face)
    local mx0, mx1 = tw + 1, SW - tw - 2
    fill(mx0, 0, mx1, TOP_H - 2, 70, 73, 79)
    local mid = floor((mx0 + mx1) / 2)
    fill(mid, 6, mid, TOP_H - 8, 100, 104, 112)
    local sp = string.format("%d°", floor(math.abs(pitch or 0) + 0.5))
    local sr = string.format("%d°", floor(math.abs(roll or 0) + 0.5))
    local room = mid - mx0 - 41
    local set = (textWidth(D.big, sp) <= room and textWidth(D.big, sr) <= room) and D.big or D.mid
    local function angle(h0, h1, ic, s)
        icon(ic, h0 + 20, cy, 225, 228, 234)
        text(set, s, (h0 + 39 + h1) / 2, cy, 255, 255, 255, "c")
    end
    angle(mx0, mid - 1, D.icons.side[clampDeg(pitch)], sp)
    angle(mid + 1, mx1, D.icons.front[clampDeg(-(roll or 0))], sr)
end

local function drawOverlays(alt, heading)
    -- altitude
    panel(4, SH - 28, 108, SH - 4, 24, 26, 30, 0.82)
    for k = 0, 6 do fill(10 + k, SH - 12 - k, 22 - k, SH - 12 - k, 255, 255, 255) end
    fill(10, SH - 10, 22, SH - 10, 255, 255, 255)
    text(D.mid, fmt(alt), 28, SH - 16, 255, 255, 255)
    -- cap
    panel(SW - 80, SH - 28, SW - 5, SH - 4, 24, 26, 30, 0.82)
    local ccx, ccy = SW - 67, SH - 16
    for yy = -7, 7 do for xx = -7, 7 do
        local d2 = xx * xx + yy * yy
        if d2 <= 49 and d2 >= 30 then px(ccx + xx, ccy + yy, 255, 255, 255) end
    end end
    local hr = math.rad(heading or 0)
    line(ccx, ccy, ccx + math.sin(hr) * 5, ccy - math.cos(hr) * 5, 255, 80, 70, 1)
    text(D.mid, string.format("%d°", floor((heading or 0) + 0.5) % 360), SW - 10, SH - 16, 255, 255, 255, "r")
    -- onglet du menu
    panel(SW / 2 - 18, SH - 13, SW / 2 + 18, SH - 1, 24, 26, 30, 0.82)
    for k = 0, 5 do px(SW / 2 - k, SH - 10 + k, 255, 255, 255); px(SW / 2 + k, SH - 10 + k, 255, 255, 255) end
end

local function machinePose(root)
    local alt, heading, pitch, roll = 0, 0, 0, 0
    pcall(function()
        local loc = Actor.getLocation(root.vehicleBody)
        local f = Actor.getForwardVector(root.vehicleBody)
        local u = Actor.getUpVector(root.vehicleBody)
        alt = loc.z or 0
        heading = (math.deg(math.atan2(f.y, f.x)) + 360) % 360
        pitch = math.deg(math.asin(max(-1, min(1, f.z))))
        local rz = f.x * u.y - f.y * u.x -- (avant x haut).z
        local rx, ry = f.y * u.z - f.z * u.y, f.z * u.x - f.x * u.z
        local rn = sqrt(rx * rx + ry * ry + rz * rz)
        if rn > 0 then roll = math.deg(math.asin(max(-1, min(1, rz / rn)))) end
    end)
    return alt, heading, pitch, roll
end

-- Relief des colonnes x0..x1-1 (x0 pair), calculé une colonne sur deux.
local function drawTerrain(x0, x1)
    for x = x0, min(SW, x1) - 1 do
        if x % 2 == 0 then renderColumn(x)
        else
            for yy = TOP_H, SH - 1 do
                local i = yy * SW + x + 1
                FR_[i], FG_[i], FB_[i] = FR_[i - 1], FG_[i - 1], FB_[i - 1]
            end
        end
    end
end
-- Barre du haut, dameuse et textes (calque refait à chaque image)
local function drawLayer(root)
    clearOverlay()
    local okM, errM = pcall(drawMachine, root)
    MROT = nil
    if not okM then log("ERREUR dameuse : " .. tostring(errM)) end
    local alt, heading, pitch, roll = machinePose(root)
    local bd, td = bladeDepth(), tracksDepth()
    drawTopBar(bd, td, pitch, roll)
    S.topSig = string.format("%.2f|%.2f|%.0f|%.0f", bd or -1, td or -1, pitch or 0, roll or 0)
    drawOverlays(alt, heading)
end
-- largeur paire des morceaux (le relief est calculé une colonne sur deux)
local function bandWidth(n) return 2 * math.ceil(SW / 2 / n) end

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

-- ---------- Boîtier 3D (formes de base du moteur, derrière la façade) ----------
local SHAPE = {
    cube = "/Engine/BasicShapes/Cube.Cube",
    cyl = "/Engine/BasicShapes/Cylinder.Cylinder",
    sphere = "/Engine/BasicShapes/Sphere.Sphere",
}
local BASIC_MAT = "/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial"
local HOUSING_DEPTH = 0.045   -- épaisseur du boîtier derrière la façade (m)
local CORNER_R = 0.0123       -- rayon des coins (30 px sur 640)

-- axes du rotateur Unreal (roulis, tangage, lacet) exprimés dans le repère de la cabine
local function rotAxes(roll, pitch, yaw)
    local sr, cr = math.sin(math.rad(roll)), math.cos(math.rad(roll))
    local sp, cp = math.sin(math.rad(pitch)), math.cos(math.rad(pitch))
    local sy, cy = math.sin(math.rad(yaw)), math.cos(math.rad(yaw))
    return { cp * cy, cp * sy, sp },
        { sr * sp * cy - cr * sy, sr * sp * sy + cr * cy, -sr * cp },
        { -(cr * sp * cy + sr * sy), cy * sr - cr * sp * sy, cr * cp }
end

-- couleur d'une pièce : matériau de base du moteur teinté, sinon verre noir de l'écran Prinoth
local MAT_MODE
local function colorize(c, r, g, b, v4)
    local ok = false
    if MAT_MODE ~= "prinoth" and pcall(PrimitiveComponent.setMaterial, c, BASIC_MAT, 0) then
        local okM, m = pcall(PrimitiveComponent.createMaterialInstanceDynamic, c, 0)
        if okM and m then
            ok = pcall(MaterialInstanceDynamic.setVector, m, "Color", Vector4:new(r, g, b, 1))
            if v4 then
                -- antennes : setVector4 attend une table Vector4 (x, y, z, w), couleur linéaire 0..1
                local col = Vector4:new(r, g, b, 1)
                for _, pname in ipairs({ "Color", "BaseColor", "Base Color", "Tint" }) do
                    if pcall(MaterialInstanceDynamic.setVector4, m, pname, col) then ok = true end
                end
            end
        end
    end
    if ok then MAT_MODE = "basic" else
        MAT_MODE = "prinoth"
        pcall(PrimitiveComponent.setMaterial, c, MAT, 0)
        local okM, m = pcall(PrimitiveComponent.createMaterialInstanceDynamic, c, 0)
        if okM and m then pcall(MaterialInstanceDynamic.setScalar, m, "EmissiveStrength", 0) end
    end
end

local function placeHousing()
    if not S.housing then return end
    local ax, ay, az = rotAxes(POSE.roll, POSE.pitch, POSE.yaw)
    for _, p in ipairs(S.housing) do
        local lx, ly, lz = p[2], p[3], p[4]
        SceneComponent.setRelativeLocation(p[1], Vector3:new(
            POSE.x + ax[1] * lx + ay[1] * ly + az[1] * lz,
            POSE.y + ax[2] * lx + ay[2] * ly + az[2] * lz,
            POSE.z + ax[3] * lx + ay[3] * ly + az[3] * lz))
        SceneComponent.setRelativeRotation(p[1], Vector3:new(POSE.roll, POSE.pitch, POSE.yaw))
    end
end

local function makeHousing(root, cab)
    local n = 0
    S.housing = {}
    local function part(mesh, lx, ly, lz, sx, sy, sz, col)
        n = n + 1
        local c = Actor.createStaticMeshComponent(root.vehicleBody, "PEC_LeicaCase" .. n, cab)
        if not c then return end
        StaticMeshComponent.setStaticMesh(c, mesh)
        pcall(SceneComponent.setCollisionEnabled, c, false)
        colorize(c, col, col, col * 1.08)
        SceneComponent.setRelativeScale(c, Vector3:new(sx, sy, sz))
        S.housing[#S.housing + 1] = { c, lx, ly, lz }
    end
    local hx, hy, r, d = POSE.h / 2, POSE.w / 2, CORNER_R, HOUSING_DEPTH
    local zc = -d / 2 - 0.0008
    local body = 0.018
    -- coque : deux pavés en croix + quatre cylindres pour les coins arrondis
    part(SHAPE.cube, 0, 0, zc, POSE.h, POSE.w - 2 * r, d, body)
    part(SHAPE.cube, 0, 0, zc, POSE.h - 2 * r, POSE.w, d, body)
    for _, sx in ipairs({ -1, 1 }) do
        for _, sy in ipairs({ -1, 1 }) do
            part(SHAPE.cyl, sx * (hx - r), sy * (hy - r), zc, 2 * r, 2 * r, d, body)
        end
    end
    -- station d'accueil au dos, bras et rotule de fixation
    part(SHAPE.cube, 0, 0, -d - 0.011, POSE.h * 0.62, POSE.w * 0.62, 0.022, 0.03)
    part(SHAPE.cyl, 0, 0, -d - 0.022 - 0.035, 0.03, 0.03, 0.07, 0.05)
    part(SHAPE.sphere, 0, 0, -d - 0.022 - 0.075, 0.045, 0.045, 0.045, 0.05)
    placeHousing()
end

local function placeTablet()
    if not S.plane then return end
    SceneComponent.setRelativeLocation(S.plane, Vector3:new(POSE.x, POSE.y, POSE.z))
    SceneComponent.setRelativeRotation(S.plane, Vector3:new(POSE.roll, POSE.pitch, POSE.yaw))
    SceneComponent.setRelativeScale(S.plane, Vector3:new(POSE.h, POSE.w, 1))
    placeHousing()
end

-- ---------- Antennes GNSS Leica CGA100 (Ø 165 x 60 mm, jaune et noire) ----------
-- Fixation : platine dans le renfoncement de la carrosserie, bras horizontal, coude à 90°,
-- mât vertical, antenne. Position de l'antenne gauche dans le repère de la machine
-- (m : avant, droite, haut), l'antenne droite est symétrique.
local ANT = { fwd = 0, right = 0, up = 0, armYaw = 180, arm = 0.12, mast = 0.18 }
local YEL_A, BLK_A, TUBE_A = { 0.80, 0.62, 0.02 }, { 0.012, 0.012, 0.013 }, { 0.03, 0.03, 0.032 }

local function vehFrame(root)
    local f = Actor.getForwardVector(root.vehicleBody)
    local u = Actor.getUpVector(root.vehicleBody)
    local r = { x = u.y * f.z - u.z * f.y, y = u.z * f.x - u.x * f.z, z = u.x * f.y - u.y * f.x }
    return Actor.getLocation(root.vehicleBody), f, r, u
end

local function placeAntennas(root, sides)
    local o, f, r, u = vehFrame(root)
    for _, side in ipairs(sides) do
        local sg = side.sign
        local function W(fw, rt, up)
            return Vector3:new(o.x + f.x * fw + r.x * rt + u.x * up, o.y + f.y * fw + r.y * rt + u.y * up, o.z + f.z * fw + r.z * rt + u.z * up)
        end
        local yaw = ANT.armYaw * sg
        local dF, dR = math.cos(math.rad(yaw)), math.sin(math.rad(yaw))
        local mF, mR, mU = ANT.fwd, ANT.right * sg, ANT.up             -- platine
        local eF, eR = mF + dF * ANT.arm, mR + dR * ANT.arm            -- coude
        local tU = mU + ANT.mast                                       -- bas de l'antenne
        local function put(c, pos, rot, sc)
            if not c then return end
            SceneComponent.setRelativeRotation(c, rot)
            SceneComponent.setRelativeScale(c, sc)
            SceneComponent.setLocation(c, pos)
        end
        local hRot = Vector3:new(0, 90, yaw)
        local vRot = Vector3:new(0, 0, 0)
        local P = side.parts
        put(P[1], W(mF, mR, mU), hRot, Vector3:new(0.11, 0.11, 0.012))                                         -- platine
        put(P[2], W(mF + dF * ANT.arm / 2, mR + dR * ANT.arm / 2, mU), hRot, Vector3:new(0.035, 0.035, ANT.arm)) -- bras
        put(P[3], W(eF, eR, mU), vRot, Vector3:new(0.05, 0.05, 0.05))                                          -- coude
        put(P[4], W(eF, eR, mU + ANT.mast / 2), vRot, Vector3:new(0.035, 0.035, ANT.mast))                     -- mât
        put(P[5], W(eF, eR, tU + 0.006), vRot, Vector3:new(0.05, 0.05, 0.012))                                 -- embase
        put(P[6], W(eF, eR, tU + 0.023), vRot, Vector3:new(0.10, 0.10, 0.022))                                 -- base jaune
        put(P[7], W(eF, eR, tU + 0.040), vRot, Vector3:new(0.168, 0.168, 0.012))                               -- jonc noir
        put(P[8], W(eF, eR, tU + 0.044), vRot, Vector3:new(0.158, 0.158, 0.020))                               -- dessus jaune
        put(P[9], W(eF, eR, tU + 0.0546), Vector3:new(0, 0, yaw), Vector3:new(0.125, 0.125, 1))                -- motif
    end
end

-- Texture du motif (partagée par toutes les antennes, libérée à la fin de la partie).
local function logoTexture()
    if S.logoRT then return S.logoRT end
    local L = D.logo
    local rt = TextureRenderTarget.createRenderTarget2D(Vector2:new(L.w, L.h))
    if not rt then return nil end
    local rows, clear, ink = {}, Vector4:new(0, 0, 0, 0), Vector4:new(14, 14, 15, 255)
    for y = 0, L.h - 1 do
        local row = {}
        for x = 0, L.w - 1 do
            row[x + 1] = (L.a:byte(y * L.w + x + 1) - 48) >= 5 and ink or clear
        end
        rows[y + 1] = row
    end
    TextureRenderTarget.writeColors(rt, rows, { offsetX = 0, offsetY = 0 })
    S.logoRT = rt
    return rt
end

local function makeAntennas(root)
    local ext = Actor.getSceneComponent(root.vehicleBody, "SK_Exterior")
    if not ext then log("antennes : SK_Exterior introuvable"); return nil end
    local defs = {
        { SHAPE.cyl, TUBE_A }, { SHAPE.cyl, TUBE_A }, { SHAPE.sphere, TUBE_A }, { SHAPE.cyl, TUBE_A },
        { SHAPE.cyl, BLK_A }, { SHAPE.cyl, YEL_A }, { SHAPE.cyl, BLK_A }, { SHAPE.cyl, YEL_A },
    }
    local sides, n = {}, 0
    for _, sg in ipairs({ 1, -1 }) do
        local side = { sign = sg, parts = {} }
        for i, df in ipairs(defs) do
            n = n + 1
            local c = Actor.createStaticMeshComponent(root.vehicleBody, "PEC_LeicaAntenna" .. n, ext)
            if not c then log("antennes : création impossible"); return nil end
            StaticMeshComponent.setStaticMesh(c, df[1])
            pcall(SceneComponent.setCollisionEnabled, c, false)
            colorize(c, df[2][1], df[2][2], df[2][3], true)
            side.parts[i] = c
        end
        -- motif imprimé sur le dessus
        local okL, eL = pcall(function()
            local tex = logoTexture()
            if not tex then return end
            n = n + 1
            local c = Actor.createStaticMeshComponent(root.vehicleBody, "PEC_LeicaAntenna" .. n, ext)
            if not c then return end
            StaticMeshComponent.setStaticMesh(c, PLANE)
            pcall(SceneComponent.setCollisionEnabled, c, false)
            PrimitiveComponent.setMaterial(c, MAT_ALPHA, 0)
            local m = PrimitiveComponent.createMaterialInstanceDynamic(c, 0)
            MaterialInstanceDynamic.setTexture(m, "SlateUI", tex)
            pcall(MaterialInstanceDynamic.setScalar, m, "OpacityFromTexture", 1.0)
            side.parts[9] = c
        end)
        if not okL then log("motif des antennes : " .. tostring(eL)) end
        sides[#sides + 1] = side
    end
    placeAntennas(root, sides)
    return sides
end

-- ---------- Création et suivi par véhicule ----------
local function modelKey(root)
    local n = nameOf(root)
    for k in pairs(MODELS) do
        if n:find(k, 1, true) then return k end
    end
    return nil
end

-- Une tablette par véhicule : si on remonte dans une machine déjà équipée, on réutilise
-- ses pièces et sa texture au lieu d'en créer de nouvelles.
local VEH = {}

local function bodyId(root)
    local b = root.vehicleBody
    return (type(b) == "table" and b.id) or b
end

local function stillValid(rec)
    if not rec or not rec.plane then return false end
    local ok, v = pcall(Object.isValid, rec.plane)
    return not ok or v ~= false
end

local function createTablet(root)
    local cab = Actor.getSceneComponent(root.vehicleBody, "SK_Cab")
    if not cab then log("cabine introuvable"); return nil end
    local plane = Actor.createStaticMeshComponent(root.vehicleBody, "PEC_LeicaTablet", cab)
    if not plane then log("création de la tablette impossible"); return nil end
    StaticMeshComponent.setStaticMesh(plane, PLANE)
    pcall(SceneComponent.setCollisionEnabled, plane, false)
    -- matériau transparent d'abord, sinon celui de l'écran Prinoth
    local mid
    if pcall(PrimitiveComponent.setMaterial, plane, MAT_ALPHA, 0) then
        local okM, m = pcall(PrimitiveComponent.createMaterialInstanceDynamic, plane, 0)
        if okM and m then mid = m end
    end
    local alphaMat = mid ~= nil
    if not mid then
        PrimitiveComponent.setMaterial(plane, MAT, 0)
        mid = PrimitiveComponent.createMaterialInstanceDynamic(plane, 0)
    end
    local rt = TextureRenderTarget.createRenderTarget2D(Vector2:new(H, W))
    if not mid or not rt then log("matériau ou texture impossible"); return nil end
    -- Double tampon : l'image suivante est envoyée dans une 2e texture cachée, puis on
    -- bascule d'un coup quand elle est complète (sinon on voyait l'écran se remplacer
    -- bande par bande, comme un balayage d'oscilloscope). Sans 2e texture, envoi direct.
    local okB, rt2 = false, nil
    if not CONTINUOUS then okB, rt2 = pcall(TextureRenderTarget.createRenderTarget2D, Vector2:new(H, W)) end
    local rec = { plane = plane, mid = mid, rt = rt, rt2 = okB and rt2 or nil, alphaMat = alphaMat, bezelDone = false, tops = {},
        param = alphaMat and "SlateUI" or "06_Emissive" }
    S.plane = plane
    placeTablet()
    local okH, eH = pcall(makeHousing, root, cab)
    if not okH then log("ERREUR boîtier 3D : " .. tostring(eH)) end
    rec.housing = S.housing
    local okA, eA = pcall(makeAntennas, root)
    if not okA then log("ERREUR antennes : " .. tostring(eA)) end
    return rec
end

-- Active la tablette du véhicule (création au premier passage).
local function activate(root)
    local key = modelKey(root)
    for k, v in pairs(MODELS[key].pose) do POSE[k] = v end
    for k, v in pairs(MODELS[key].ant) do ANT[k] = v end
    local id = bodyId(root)
    local rec = VEH[id]
    if not stillValid(rec) then
        S.housing = nil
        rec = createTablet(root)
        if not rec then return false end
        VEH[id] = rec
    end
    S.root, S.plane, S.mid, S.rt, S.alphaMat, S.housing = root, rec.plane, rec.mid, rec.rt, rec.alphaMat, rec.housing
    S.back = rec.rt2
    S.rec = rec
    S.res, S.step, S.blit, S.busy, S.topShown = nil, nil, nil, false, nil
    if rec.bezelDone then
        S.phase, S.qT, S.redraw = "live", QUERY_PERIOD, true
    else
        S.phase, S.initX = "init", 0
    end
    return true
end

local function query(root)
    if S.busy or not SnowSystem or not SnowSystem.querySnowHeightGrid then return end
    S.busy, S.busyT = true, 0
    local loc = Actor.getLocation(root.vehicleBody)
    local fwd = Actor.getForwardVector(root.vehicleBody)
    local frame = { loc = loc:clone(), fwd = fwd:clone() }
    pcall(function()
        frame.right = Actor.getRightVector(root.vehicleBody)
        frame.up = Actor.getUpVector(root.vehicleBody)
    end)
    local target = root
    local ok, err = pcall(SnowSystem.querySnowHeightGrid, loc:clone(), fwd:clone(), CELL_M, BACK, FWD, SIDE, function(state, res)
        S.busy = false
        -- résultat ignoré si on a changé de véhicule entre-temps
        if S.root == target and type(res) == "table" and type(res.heightsM) == "table" then
            res.pecLoc, res.pecFwd, res.pecRight, res.pecUp = frame.loc, frame.fwd, frame.right, frame.up
            S.res, S.newRes = res, true
        end
    end)
    if not ok then S.busy = false; log("ERREUR neige : " .. tostring(err)) end
end

-- Les textures de rendu sont gardées en mémoire par le moteur : il faut les libérer avant
-- la fermeture du niveau, sinon Unreal plante en quittant (« World Leaks »).
local function destroyObject(o)
    if o == nil then return true end
    local ok = pcall(Object.destroy, o)
    if not ok and type(o) == "table" and o.id then ok = pcall(Object.destroy, o.id) end
    return ok
end
local function releaseAll()
    local bad = 0
    for _, rec in pairs(VEH) do
        if rec.rt then
            pcall(MaterialInstanceDynamic.setTexture, rec.mid, rec.alphaMat and "SlateUI" or "06_Emissive", nil)
            if not destroyObject(rec.rt) then bad = bad + 1 end
            rec.rt = nil
        end
        if rec.rt2 then
            if not destroyObject(rec.rt2) then bad = bad + 1 end
            rec.rt2 = nil
        end
    end
    if S.logoRT then
        if not destroyObject(S.logoRT) then bad = bad + 1 end
        S.logoRT = nil
    end
    VEH = {}
    if bad > 0 then log("ERREUR : " .. bad .. " texture(s) non libérée(s)") end
end

-- ---------- Écran allumé / éteint ----------
-- L'écran ne s'allume que si le joueur est dans la machine et que le moteur tourne.
local function motorRunning(root)
    local on = true
    pcall(function()
        local motor = VehicleMotorComponent and root:getComponentOfType(VehicleMotorComponent)
        if motor then on = motor:isMotorRunning() and true or false end
    end)
    return on
end

-- Éteindre = remettre la dalle noire de la façade, en 4 bandes (une par image).
local BLANK_BANDS = 4
local function updateScreens(activeRec)
    for _, rec in pairs(VEH) do
        if rec.bezelDone then
            if rec == activeRec then
                if not rec.screenOn then
                    rec.screenOn, rec.blank = true, nil
                    S.redraw, S.qT = true, QUERY_PERIOD
                end
            elseif rec.screenOn then
                rec.screenOn, rec.blank = false, 0
            end
        end
        if rec.blank and rec.rt then
            local band = math.ceil(SW / BLANK_BANDS)
            local x0 = rec.blank * band
            local w = math.min(band, SW - x0)
            if w > 0 then
                writeRegion(SX0 + x0, SY0, w, SH, bezel, rec.rt)
                if rec.rt2 then writeRegion(SX0 + x0, SY0, w, SH, bezel, rec.rt2) end
                rec.tops = {}
                S.topShown = nil
            end
            rec.blank = rec.blank + 1
            if rec.blank >= BLANK_BANDS then rec.blank = nil end
        end
    end
end

-- ---------- Boucle ----------
local listener = {}
function listener:update(dt)
    if S.phase == "dead" or not dt or dt <= 0 then return end
    if S.phase == "closed" then
        -- nouvelle partie : on peut de nouveau équiper les machines
        if g_scenario ~= nil and g_scenario ~= S.closedScenario then S.phase = "off" else return end
    end
    local ok, err = pcall(function()
        local root = localVehicle()
        if not valid(root) or not modelKey(root) then root = nil end
        if root and S.root ~= root then
            if not activate(root) then S.phase = "dead"; return end
        elseif not root and S.root then
            -- le joueur est descendu : plus de dessin en cours, l'écran s'éteint
            S.root, S.step, S.blit, S.redraw = nil, nil, nil, false
        end
        local on = root ~= nil and S.phase == "live" and motorRunning(root)
        updateScreens(on and S.rec or nil)
        if not root then return end
        if S.phase == "init" then
            -- façade : 40 colonnes par image
            local x0 = S.initX
            local w = math.min(40, W - x0)
            writeRegion(x0, 0, w, H, bezel)
            if S.back then writeRegion(x0, 0, w, H, bezel, S.back) end
            if S.rec then S.rec.tops = {} end
            S.topShown = nil
            S.initX = x0 + w
            if S.initX >= W then
                if S.alphaMat then
                    local okT, e = pcall(MaterialInstanceDynamic.setTexture, S.mid, "SlateUI", S.rt)
                    pcall(MaterialInstanceDynamic.setScalar, S.mid, "OpacityFromTexture", 1.0)
                    if not okT then log("ERREUR SlateUI : " .. tostring(e)) end
                else
                    pcall(MaterialInstanceDynamic.setTexture, S.mid, "06_Emissive", S.rt)
                    pcall(MaterialInstanceDynamic.setScalar, S.mid, "EmissiveStrength", 1.0)
                end
                S.rec.bezelDone, S.rec.screenOn = true, false   -- la façade contient la dalle éteinte
                S.phase, S.qT, S.redraw = "live", QUERY_PERIOD, false
            end
            return
        end
        if not on then
            S.step, S.blit, S.redraw = nil, nil, false
            return
        end
        -- relevés du terrain en attente (quelques dizaines par image)
        if TERR.ok then
            local okL, l = pcall(Actor.getLocation, root.vehicleBody)
            if okL and l then traceTerrain(l.z) end
        end
        -- mesures de neige (une par seconde)
        S.qT = (S.qT or 0) + dt
        S.rT = (S.rT or 0) + dt
        if S.busy then
            S.busyT = (S.busyT or 0) + dt
            if S.busyT > 5 then S.busy = false end
        elseif S.qT >= QUERY_PERIOD then
            S.qT = 0
            query(root)
        end
        -- Dessin puis envoi de l'image, en petits morceaux enchaînés tant que le temps
        -- passé dans cette image du jeu reste sous FRAME_BUDGET (au moins un morceau).
        local clock = os and os.clock
        local t0 = clock and clock() or 0
        local units = 0
        repeat
            units = units + 1
            local done = false
            if not S.step and not S.blit then
                if not (S.res and (S.redraw or S.rT >= REDRAW_PERIOD)) then break end
                S.redraw, S.rT = false, 0
                S.step = 0
                if S.newRes or not G.h then
                    S.newRes = false
                    prepareGrid(S.res)   -- nouvelle mesure de neige : un morceau à elle seule
                end
            elseif S.step == 0 then
                G.mot = motionFrom(root)
                drawLayer(root)
                S.step = 1
                if CONTINUOUS and S.topSig ~= S.topShown then
                    -- barre du haut envoyée d'un bloc (pas de chiffres à moitié renouvelés)
                    writeScreen(0, SW, 0, TOP_H)
                    S.topShown = S.topSig
                end
            elseif CONTINUOUS then
                -- tranche suivante : relief calculé pour la position du moment, puis envoyé
                local band = bandWidth(SWEEP_CHUNKS)
                local x0 = (S.step - 1) * band
                local w = math.min(band, SW - x0)
                G.mot = motionFrom(root)
                if w > 0 then
                    drawTerrain(x0, x0 + w)
                    writeScreen(x0, w, TOP_H, SH)
                end
                S.step = S.step + 1
                if x0 + w >= SW then S.step, done = nil, true end
            elseif S.step then
                local band = bandWidth(DRAW_BANDS)
                local x0 = (S.step - 1) * band
                drawTerrain(x0, x0 + band)
                S.step = S.step + 1
                if x0 + band >= SW then S.step, S.blit = nil, 0 end
            else
                local band = math.ceil(SW / BLIT_BANDS)
                local x0 = S.blit * band
                local w = math.min(band, SW - x0)
                local rec = S.rec
                local tops = rec and rec.tops
                local sameTop = tops and S.back and tops[S.back] == S.topSig
                if w > 0 then writeScreen(x0, w, sameTop and TOP_H or 0, SH) end
                S.blit = S.blit + 1
                if S.blit >= BLIT_BANDS then
                    S.blit, done = nil, true
                    if rec and S.back and rec.rt2 then
                        -- image complète : on l'affiche d'un coup, l'ancienne devient la cachée
                        local okS = pcall(MaterialInstanceDynamic.setTexture, S.mid, rec.param, S.back)
                        if okS then
                            if tops then tops[S.back] = S.topSig end
                            rec.rt, rec.rt2 = rec.rt2, rec.rt
                            S.rt, S.back = rec.rt, rec.rt2
                        end
                    end
                end
            end
            if done then break end   -- une image complète au plus par image du jeu
        until (clock and clock() - t0 >= FRAME_BUDGET) or (not clock and units >= 2)
    end)
    if not ok then log("ERREUR : " .. tostring(err)); S.phase = "dead" end
end

-- Fin de partie ou fermeture du jeu : libérer les textures et ne plus rien recréer
-- avant la partie suivante.
local function shutdown()
    releaseAll()
    S.root, S.rec, S.res, S.blit, S.step, S.busy = nil, nil, nil, nil, nil, false
    S.plane, S.mid, S.rt, S.back, S.housing = nil, nil, nil, nil, nil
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

if D then
    EventManager.addModListener(listener)
else
    log("ERREUR : LeicaData.lua non chargé")
end
