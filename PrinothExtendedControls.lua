-- Prinoth Extended Controls (WRS3, build df1205) : réglages de fraise et infos du treuil
-- pour les dameuses Prinoth. La tablette Leica est dans Leica.lua.
--
-- Décalage parallèle de la fraise verrouillée (d'après TillerComponent.lua) : le lacet
-- de la fraise est piloté par un proxy hydraulique sur l'os charnière TillerAttach-Main de la dameuse ;
-- verrouillée, le jeu impose 0°. Le mod impose θ = asin(décalage / bras) à la
-- charnière et contre-tourne l'os d'attache TillerAttach-Socket de -θ :
-- la fraise se décale latéralement en restant parallèle (parallélogramme).
-- Les axes des os ne sont pas documentés : une calibration automatique les mesure.

local T = { version = "1.6.2" }

-- ---------- Textes affichés (français si le jeu est en français, sinon anglais) ----------
local TXT = {
    fr = {
        offset = "Décalage fraise", center = "Recentrage fraise", depth = "Profondeur fraise",
        rot = "Vitesse rotation fraise", pressure = "Pression d'appui fraise", winch = "Force du treuil",
        centered = "centrée", right = "D", left = "G", floating = "flottante", dec = ",",
        sndEngine = "Moteur des Prinoth", sndEngineDesc = "Volume du moteur des dameuses Prinoth (mod Prinoth Extended Controls).",
        sndTracks = "Chenilles des Prinoth", sndTracksDesc = "Volume des chenilles et de la neige des dameuses Prinoth (mod Prinoth Extended Controls).",
        sndSignals = "Bips et klaxon des Prinoth", sndSignalsDesc = "Volume du bip de recul, du bip de marche avant et du klaxon des dameuses Prinoth (mod Prinoth Extended Controls).",
        sndEnginePB = "Moteur des PistenBully", sndEnginePBDesc = "Volume du moteur des dameuses Kässbohrer PistenBully (mod Prinoth Extended Controls).",
        sndTracksPB = "Chenilles des PistenBully", sndTracksPBDesc = "Volume des chenilles et de la neige des dameuses Kässbohrer PistenBully (mod Prinoth Extended Controls).",
        sndSignalsPB = "Bips et klaxon des PistenBully", sndSignalsPBDesc = "Volume du bip de recul, du bip de marche avant et du klaxon des dameuses Kässbohrer PistenBully (mod Prinoth Extended Controls).",
        modTag = " (mod Prinoth Extended Controls)",
        keyShiftLeft = "Fraise : décalage à gauche", keyShiftCenter = "Fraise : recentrer",
        keyShiftRight = "Fraise : décalage à droite", keyDepthLess = "Fraise : moins profond",
        keyDepthMore = "Fraise : plus profond", keyRotation = "Fraise : vitesse de rotation",
        keyPressureMore = "Fraise : plus de pression d'appui", keyPressureLess = "Fraise : moins de pression d'appui",
        keyWinchMore = "Treuil : plus de force", keyWinchLess = "Treuil : moins de force",
    },
    en = {
        offset = "Tiller offset", center = "Center tiller", depth = "Tiller depth",
        rot = "Tiller rotation speed", pressure = "Tiller down pressure", winch = "Winch force",
        centered = "centered", right = "R", left = "L", floating = "floating", dec = ".",
        sndEngine = "Prinoth engine", sndEngineDesc = "Engine volume of the Prinoth groomers (Prinoth Extended Controls mod).",
        sndTracks = "Prinoth tracks", sndTracksDesc = "Track and snow volume of the Prinoth groomers (Prinoth Extended Controls mod).",
        sndSignals = "Prinoth beeps and horn", sndSignalsDesc = "Volume of the reverse beep, forward beep and horn of the Prinoth groomers (Prinoth Extended Controls mod).",
        sndEnginePB = "PistenBully engine", sndEnginePBDesc = "Engine volume of the Kässbohrer PistenBully groomers (Prinoth Extended Controls mod).",
        sndTracksPB = "PistenBully tracks", sndTracksPBDesc = "Track and snow volume of the Kässbohrer PistenBully groomers (Prinoth Extended Controls mod).",
        sndSignalsPB = "PistenBully beeps and horn", sndSignalsPBDesc = "Volume of the reverse beep, forward beep and horn of the Kässbohrer PistenBully groomers (Prinoth Extended Controls mod).",
        modTag = " (Prinoth Extended Controls mod)",
        keyShiftLeft = "Tiller: shift left", keyShiftCenter = "Tiller: center",
        keyShiftRight = "Tiller: shift right", keyDepthLess = "Tiller: shallower",
        keyDepthMore = "Tiller: deeper", keyRotation = "Tiller: rotation speed",
        keyPressureMore = "Tiller: more down pressure", keyPressureLess = "Tiller: less down pressure",
        keyWinchMore = "Winch: more force", keyWinchLess = "Winch: less force",
    },
}
local function tr(key)
    local lang = "en"
    pcall(function() lang = g_l10n:getLanguage() end)
    local t = TXT[lang == "fr" and "fr" or "en"]
    return t[key] or TXT.en[key] or key
end

local MAX_OFFSET_M = 0.45   -- Bison X et Leitwolf : 45 cm de chaque côté
local STEP_M = 0.05
local AXES = { x = { 1, 0, 0 }, y = { 0, 1, 0 }, z = { 0, 0, 1 } }

local S = setmetatable({}, { __mode = "k" })  -- état par fraise (composant)

-- Géométrie des fraises Prinoth, mesurée en jeu (build df1205) :
-- yawSign/arm/hingeXPerDeg : charnière ; counterAxis/counterSign : contre-rotation
-- de l'os d'attache ; rollGain : effet d'une rotation de l'os sur le roulis.
local CAL = {
    WRS_BisonXTiller = { yawSign = -1, arm = 1.147, hingeXPerDeg = -0.1805,
                         counterAxis = "z", counterSign = -1, rollGain = -1 },
    WRS_LeitwolfTiller = { yawSign = -1, arm = 1.377, hingeXPerDeg = 0.0672,
                           counterAxis = "z", counterSign = -1, rollGain = -0.992 },
    WRS_HuskyTiller = { yawSign = -1, arm = 0.701, hingeXPerDeg = 0.1887,
                        counterAxis = "z", counterSign = -1, rollGain = -1 },
}
local ROLL_DIVERGE_DEG = 6 -- au-delà, la correction est jugée dans le mauvais sens
local ROLL_RATE = 1.5      -- vitesse de la correction de roulis (1/s)
local ROLL_MAX_DEG = 10
-- Contre-rotation de lacet : suit la consigne de la charnière à cette vitesse (unités/s),
-- puis une boucle fermée sur le lacet mesuré rattrape l'écart restant.
local FF_RATE = 10
local YAW_RATE = 1.5
local YAW_MAX_DEG = 6
local YAW_DIVERGE_DEG = 8

local function log(s) print("[Prinoth EC] " .. tostring(s)) end
-- Résultats multiples d'un appel (nil compris), pour les rendre tels quels après coup
local function packResults(...) return { n = select("#", ...), ... } end
local unpackResults = unpack or table.unpack
local function clamp(x, lo, hi) return math.max(lo, math.min(hi, x)) end
local function cm(m) return string.format("%d cm", math.floor(m * 100 + (m >= 0 and 0.5 or -0.5))) end

local function valid(v)
    return v and v.vehicleBody ~= nil and Object.isValid(v.vehicleBody.id)
end

local function localVehicle()
    if not g_scenario or not g_vehicleManager then return nil end
    return g_vehicleManager:getVehicleForUser(g_scenario:getLocalPlayer())
end

local function modelOf(c)
    return (c._dataTable and c._dataTable.contentName) or "?"
end

-- Le mod ne s'applique qu'aux dameuses Prinoth (Bison X, Leitwolf, Husky).
local PRINOTH = { "bison", "leitwolf", "husky", "prinoth" }
local function isPrinothName(n)
    n = tostring(n or ""):lower()
    for _, p in ipairs(PRINOTH) do
        if n:find(p, 1, true) then return true end
    end
    return false
end

local function vehicleName(v)
    local n
    pcall(function()
        local dt = rawget(v, "_dataTable") or v._dataTable
        n = (dt and dt.contentName) or v.contentName or v.name
    end)
    return n
end

-- ---------- Kässbohrer PistenBully ----------
-- Les touches du mod fonctionnent aussi sur les PistenBully 100, 600, 600 W, 800 et 800 W.
-- Le panneau HUD, l'écran de bord et la tablette Leica restent réservés aux Prinoth :
-- seules les fonctions des touches demandent les PistenBully (paramètre « controls »).
local PB_NAMES = {
    pistenbully100 = true, pistenbully600 = true, pistenbully600w = true, pistenbully600winch = true,
    pistenbully800 = true, pistenbully800w = true, pistenbully800winch = true,
}
local function isPB(root)
    if not root then return false end
    local name = tostring(root.contentName or vehicleName(root) or ""):lower():gsub("[^%w]", ""):gsub("^wrs", "")
    return PB_NAMES[name] == true
end
local function getTiller(controls)
    local root = localVehicle()
    if not valid(root) or not TillerComponent then return nil end
    local pb = controls and isPB(root)
    if pb then
        local direct = root:getComponentOfType(TillerComponent)
        if direct then return direct, root end
    end
    for _, v in ipairs(g_vehicleManager:getRegisteredVehicles()) do
        if valid(v) and v ~= root and v:getParentVehicle() == root then
            local c = v:getComponentOfType(TillerComponent)
            if c then
                if pb then return c, root end
                if isPrinothName(modelOf(c)) or isPrinothName(vehicleName(root)) then return c end
                return nil
            end
        end
    end
    return nil
end

local function state(c)
    local st = S[c]
    if not st then st = { offset = 0 }; S[c] = st end
    return st
end

local function isLockedDown(c)
    return c.requestedYaw == ETillerYawMode.center and c.requestedLift == ETillerLiftMode.down
end

-- Position et lacet de la fraise dans le repère de la dameuse.
local function relativePose(c)
    local root, tv = rawget(c, "parentVehicle"), rawget(c, "vehicle")
    if not valid(root) or not valid(tv) then return nil end
    local p, q = Actor.getLocation(root.vehicleBody), Actor.getLocation(tv.vehicleBody)
    local f, g = Actor.getForwardVector(root.vehicleBody), Actor.getForwardVector(tv.vehicleBody)
    local n = math.sqrt(f.x * f.x + f.y * f.y)
    local dx, dy = q.x - p.x, q.y - p.y
    -- Roulis relatif : inclinaison de l'axe gauche/droite de la fraise par
    -- rapport au « haut » de la dameuse.
    local r, u = Actor.getRightVector(tv.vehicleBody), Actor.getUpVector(root.vehicleBody)
    local dot = clamp(r.x * u.x + r.y * u.y + r.z * u.z, -1, 1)
    return {
        right = (-dx * f.y + dy * f.x) / n,
        yaw = math.deg(math.atan2(-f.y * g.x + f.x * g.y, f.x * g.x + f.y * g.y)),
        roll = math.deg(math.asin(dot)),
    }
end


-- ---------- Calculs du décalage ----------

-- Angle (unités de setAxisTarget) à imposer à la charnière, ou 0.
-- Géométrie estimée des PistenBully, gardée par fraise : elle ne touche pas la calibration des Prinoth.
local function calibration(c)
    return (S[c] and S[c].pbGeometry) or CAL[modelOf(c)]
end
local function shiftYaw(c)
    local st = S[c]
    if not st or not isLockedDown(c) then return 0 end
    local cal = calibration(c)
    if not cal or math.abs(st.offset) < 0.001 then return 0 end
    if tostring(modelOf(c)):lower():find("husky", 1, true) then return 0 end
    local s = clamp(st.offset / cal.arm, -0.5, 0.5)
    return math.deg(math.asin(s)) * cal.yawSign
end

-- Vecteur de contre-rotation de l'os d'attache (lacet + correction de roulis), ou nil.
local function counterVec(c)
    local st = S[c]
    if not st or c.requestedYaw ~= ETillerYawMode.center then return nil end
    local out = { 0, 0, 0 }
    local any = false
    local cal = calibration(c)
    if cal then
        -- Consigne suivie progressivement (st.ffYaw) + correction mesurée du lacet.
        local v = AXES[cal.counterAxis]
        local k = cal.counterSign * (st.ffYaw or 0) + (st.yawCorr or 0)
        if math.abs(k) >= 0.01 then
            out[1], out[2], out[3] = v[1] * k, v[2] * k, v[3] * k
            any = true
        end
    end
    local roll = st.rollCorr or 0
    if math.abs(roll) >= 0.01 then
        out[1] = out[1] + roll
        any = true
    end
    return any and out or nil
end

-- Correction de roulis en boucle fermée : tant que la fraise est décalée, on
-- ramène son roulis relatif à celui qu'elle avait centrée.
local function updateRoll(c, dt)
    local st = S[c]
    if not st then return end
    local cal = calibration(c)
    local active = cal and cal.rollGain and isLockedDown(c) and math.abs(shiftYaw(c)) > 0.01
    if not active then
        -- Centrée : mémorise le roulis de référence, relâche la correction.
        if isLockedDown(c) and math.abs(st.offset) < 0.001 and (st.rollCorr or 0) == 0 then
            local p = relativePose(c)
            if p then st.rollBase = p.roll end
        end
        if st.rollCorr and st.rollCorr ~= 0 then
            local r = st.rollCorr * math.max(0, 1 - 3 * dt)
            st.rollCorr = math.abs(r) < 0.02 and 0 or r
        end
        return
    end
    local p = relativePose(c)
    if not p then return end
    local err = p.roll - (st.rollBase or 0)
    -- Garde-fou : si le roulis s'emballe alors que la correction est déjà
    -- importante, son sens est faux : on l'inverse une fois, puis on la coupe.
    if math.abs(err) > ROLL_DIVERGE_DEG and math.abs(st.rollCorr or 0) > ROLL_DIVERGE_DEG * 0.8 then
        st.rollCorr = 0
        if not cal.rollFlipped then
            cal.rollGain, cal.rollFlipped = -cal.rollGain, true
        else
            cal.rollGain = false
        end
        return
    end
    local step = -err / cal.rollGain * math.min(1, ROLL_RATE * dt)
    st.rollCorr = clamp((st.rollCorr or 0) + step, -ROLL_MAX_DEG, ROLL_MAX_DEG)
end

-- Lacet : consigne suivie progressivement + boucle fermée sur le lacet mesuré.
-- Mesures : 1° de contre-rotation de plus fait tourner la fraise de +1° (gain +1).
local function updateYaw(c, dt)
    local st = S[c]
    if not st then return end
    local target = shiftYaw(c)
    local ff = st.ffYaw or 0
    local stepFF = FF_RATE * dt
    if math.abs(target - ff) <= stepFF then ff = target else ff = ff + (target > ff and stepFF or -stepFF) end
    st.ffYaw = ff
    local p = relativePose(c)
    if not p then return end
    local centered = math.abs(st.offset) < 0.001 and math.abs(ff) < 0.01
    if not isLockedDown(c) or centered then
        if isLockedDown(c) and centered and math.abs(st.yawCorr or 0) < 0.02 then st.yawBase = p.yaw end
        if st.yawCorr and st.yawCorr ~= 0 then
            local r = st.yawCorr * math.max(0, 1 - 3 * dt)
            st.yawCorr = math.abs(r) < 0.02 and 0 or r
        end
        return
    end
    if st.yawDisabled then return end
    local err = p.yaw - (st.yawBase or 0)
    if math.abs(err) > YAW_DIVERGE_DEG and math.abs(st.yawCorr or 0) > YAW_MAX_DEG * 0.9 then
        st.yawCorr, st.yawDisabled = 0, true
        return
    end
    st.yawCorr = clamp((st.yawCorr or 0) - err * math.min(1, YAW_RATE * dt), -YAW_MAX_DEG, YAW_MAX_DEG)
end

-- ---------- Crochets sur TillerComponent ----------

local orig = {
    updateHydraulicAxisTargets = TillerComponent.updateHydraulicAxisTargets,
    isYawCentered = TillerComponent.isYawCentered,
    applyAttachSocketBoneRotation = TillerComponent.applyAttachSocketBoneRotation,
    syncAttachSocketRotation = TillerComponent.syncAttachSocketRotation,
}

TillerComponent.updateHydraulicAxisTargets = function(self, dt)
    orig.updateHydraulicAxisTargets(self, dt)
    local st = S[self]
    if not st or not self._hydraulicProxy then return end
    -- Fraise relevée (manuellement ou en marche arrière) : retour au centre.
    if self.requestedLift == ETillerLiftMode.up and math.abs(st.offset) > 0.001 then
        st.offset = 0
    end
    pcall(updateRoll, self, dt or 0)
    pcall(updateYaw, self, dt or 0)
    local ok, err = pcall(function()
        local yaw = shiftYaw(self)
        if yaw ~= 0 then
            VehicleHydraulicProxy.setAxisTarget(self._hydraulicProxy, EEulerDriveAxis.yaw, yaw)
        end
    end)
    if not ok then log("ERREUR charnière : " .. tostring(err)); S[self] = nil end
end

TillerComponent.isYawCentered = function(self, transform)
    local yaw = S[self] and shiftYaw(self) or 0
    if yaw == 0 or not transform or not transform.rotation then
        return orig.isYawCentered(self, transform)
    end
    local cal = calibration(self)
    local per = (cal and cal.hingeXPerDeg) or 1
    local expected = yaw * per
    return math.abs(transform.rotation.x - expected) <= 0.5
        or math.abs(math.abs(transform.rotation.x) - math.abs(expected)) <= 0.5
end

TillerComponent.applyAttachSocketBoneRotation = function(self, angleDeg)
    local cv = S[self] and counterVec(self)
    if not cv or not self._attachSocketBoneCfg then
        return orig.applyAttachSocketBoneRotation(self, angleDeg)
    end
    local axis = self.settings.attachSocketAxis or TillerComponent.DEFAULT_ATTACH_SOCKET_AXIS
    local base = TillerComponent._axisVec(axis, angleDeg)
    local rot = Vector3:new(base.x + cv[1], base.y + cv[2], base.z + cv[3])
    local st = S[self]
    local key = angleDeg + cv[1] + cv[2] * 10 + cv[3] * 100
    if g_isHost then
        if not st.lastRep or math.abs(key - st.lastRep) > 0.25 then
            self:applyBoneRotationAndReplicate(self._attachSocketBoneCfg, rot)
            st.lastRep = key
            self._lastReplicatedAttachSocketAngleDeg = angleDeg
        else
            self:applyBoneRotation(self._attachSocketBoneCfg, rot)
        end
    else
        self:applyBoneRotationLocal(self._attachSocketBoneCfg, rot)
    end
end

-- Le jeu ne réapplique l'os que si l'angle de levage change : on force
-- la mise à jour quand la contre-rotation varie.
local function refreshSocket(c)
    local st = S[c]
    if not st then return end
    local ok, cv = pcall(counterVec, c)
    if not ok then cv = nil end
    local sig = cv and (cv[1] + cv[2] * 10 + cv[3] * 100) or 0
    if math.abs(sig - (st.lastCounterSig or 0)) > 0.05 then
        st.lastCounterSig = sig
        c:applyAttachSocketBoneRotation(c._attachSocketAngleDeg or c:getAttachSocketTargetDegrees())
    end
end

local CLOCK = 0
TillerComponent.syncAttachSocketRotation = function(self, dt)
    if S[self] then S[self].syncedAt = CLOCK end
    orig.syncAttachSocketRotation(self, dt)
    refreshSocket(self)
end

-- Le jeu n'actualise pas toujours l'os d'attache : si ce n'est pas fait depuis 0,1 s,
-- on fait avancer nous-mêmes l'angle vers sa consigne (réglage de profondeur).
local function pumpSocket(c, dt)
    local st = S[c]
    if not st then return end
    if st.syncedAt and CLOCK - st.syncedAt < 0.1 then return end
    pcall(TillerComponent.syncAttachSocketRotation, c, dt)
end

-- ---------- Consigne de décalage (touches 7/8/9) ----------

local function offsetAllowed(c)
    return not tostring(modelOf(c)):lower():find("husky", 1, true)
end

local function setOffset(c, m)
    local st = state(c)
    if not offsetAllowed(c) then
        st.offset = 0
        return nil   -- Husky : fonction désactivée, sans message
    end
    st.offset = clamp(m, -MAX_OFFSET_M, MAX_OFFSET_M)
    local txt
    if math.abs(st.offset) < 0.001 then
        txt = "Fraise recentrée."
    else
        txt = "Décalage : " .. cm(math.abs(st.offset)) .. " à " .. (st.offset > 0 and "droite" or "gauche") .. "."
    end
    if not isLockedDown(c) then txt = txt .. " Il s'appliquera fraise baissée et verrouillée." end
    return txt
end


-- ---------- Profondeur de travail et vitesse de rotation ----------
-- Profondeur : le jeu asservit l'angle de levage pour garder la pointe de la
-- fraise à settings.groundContactTargetDepthM sous la surface ; on décale cette
-- consigne pour la fraise concernée seulement (sans toucher aux réglages partagés).
-- Rotation : l'arbre tourne à bone.rpm (1600 tr/min par défaut). Purement visuel.

local DEPTH_STEP_M = 0.02
local DEPTH_MAX_M = 0.20
local ROT_STEPS = { 1.0, 0.75, 0.5, 0.25, 0 }   -- la rotation ne dépasse pas 100 %

local origCompute = TillerComponent.computeGroundContactLiftTargetDegrees
TillerComponent.computeGroundContactLiftTargetDegrees = function(self)
    local st = S[self]
    local d = st and st.depthDelta
    if not d or d == 0 or type(self.settings) ~= "table" then return origCompute(self) end
    local s = self.settings
    local base = s.groundContactTargetDepthM
    s.groundContactTargetDepthM = (base or 0) + d
    local ok, a, b = pcall(origCompute, self)
    -- Le jeu ne corrige que si la fraise est trop enfoncée : quand la consigne est plus
    -- profonde que la position actuelle, il la laisse où elle est. On la fait descendre.
    if ok and type(a) == "number" and self.hasGroundContact then
        pcall(function()
            local arm, cd = self._groundContactArmLengthM, self._contactDepthM
            if not arm or arm <= 0 or not cd then return end
            local err = cd - s.groundContactTargetDepthM
            if err >= -0.003 then return end
            local gain = s.groundContactCorrectionGain or 0.2
            local cur = self:getCurrentLiftDegrees()
            local lo, hi = self:getLiftAngleLimits()
            if cur and lo and hi then
                a = clamp(cur + math.deg(math.asin(clamp(err / arm, -1, 1))) * gain, lo, hi)
            end
        end)
    end
    s.groundContactTargetDepthM = base
    if not ok then error(a) end
    return a, b
end

local origRot = TillerComponent.updateRotatingBones
TillerComponent.updateRotatingBones = function(self, dt)
    local st = S[self]
    local f = st and st.rotFactor
    local bones = type(self.settings) == "table" and self.settings.rotatingBones
    if not f or f == 1 or type(bones) ~= "table" then return origRot(self, dt) end
    local saved = {}
    for i, b in ipairs(bones) do
        saved[i] = b.rpm
        b.rpm = (b.rpm or TillerComponent.DEFAULT_SNOWBLOWER_RPM) * f
    end
    local ok, err = pcall(origRot, self, dt)
    for i, b in ipairs(bones) do b.rpm = saved[i] end
    if not ok then error(err) end
end

-- Profondeur en % : 0 % = réglage d'origine du jeu, 100 % = +20 cm.
local function depthText(st)
    local d = st and st.depthDelta or 0
    return string.format("%d %%", math.floor(d / DEPTH_MAX_M * 100 + 0.5))
end

local function rotText(st)
    return string.format("%d %%", math.floor((st and st.rotFactor or 1) * 100 + 0.5))
end

local function changeDepth(c, delta)
    local st = state(c)
    st.depthDelta = clamp((st.depthDelta or 0) + delta, 0, DEPTH_MAX_M)
    -- En jeu, la consigne de profondeur de contact se voit comme un changement d'angle :
    -- c'est donc le réglage « gavage » pour le joueur (touches I/M).
    return "Pression d'appui fraise : " .. depthText(st)
end

local function cycleRotation(c)
    local st = state(c)
    st.rotIdx = (st.rotIdx or 1) % #ROT_STEPS + 1
    st.rotFactor = ROT_STEPS[st.rotIdx]
    return "Vitesse rotation fraise : " .. rotText(st)
end

-- ---------- Gavage (angle de la fraise par rapport au sol) ----------
-- Le jeu tourne l'os d'attache d'un angle qui dépend du levage ; fraise baissée
-- il vaut ~0°. On y ajoute un décalage : la fraise pique ou se relève.

local GAVAGE_STEP_DEG = 1
local GAVAGE_MAX_DEG = 10

local origSocketTarget = TillerComponent.getAttachSocketTargetDegrees
TillerComponent.getAttachSocketTargetDegrees = function(self)
    local v = origSocketTarget(self)
    local st = S[self]
    if st and st.gavage and st.gavage ~= 0 and self.requestedLift == ETillerLiftMode.down then
        return v + st.gavage
    end
    return v
end

-- Gavage en % : 50 % = angle d'origine, 0 % = -10°, 100 % = +10°.
-- Affiché comme « profondeur » : angle d'attache -10° = 100 %, 0° = 50 %, +10° = 0 %.
local function profFraction(st)
    local g = st and st.gavage or 0
    return (GAVAGE_MAX_DEG - g) / (2 * GAVAGE_MAX_DEG)
end
local function gavageText(st)
    return string.format("%d %%", math.floor(profFraction(st) * 100 + 0.5))
end

local function changeGavage(c, delta)
    local st = state(c)
    st.gavage = clamp((st.gavage or 0) + delta, -GAVAGE_MAX_DEG, GAVAGE_MAX_DEG)
    -- L'angle de l'attache se voit comme un changement de profondeur : réglage
    -- « profondeur » pour le joueur (touches / et *).
    return "Profondeur fraise : " .. gavageText(st)
end

-- ---------- Treuil : longueur de câble, force et réglage de la force ----------
-- RopeWinchComponent applique lerp(_forceMin, _forceMax, _forceLerp) newtons
-- (1,2 à 46 kN par défaut) ; on met les deux bornes à l'échelle pour le treuil
-- concerné : la force est proportionnelle au réglage et 0 % donne vraiment 0.

local W = setmetatable({}, { __mode = "k" })
local WINCH_STEP = 0.1
local WINCH_MIN, WINCH_MAX = 0, 1

local function findOnVehicle(root, cls)
    if not cls or not valid(root) then return nil end
    local c = root:getComponentOfType(cls)
    if c then return c end
    for _, v in ipairs(g_vehicleManager:getRegisteredVehicles()) do
        if valid(v) and v:getParentVehicle() == root then
            c = v:getComponentOfType(cls)
            if c then return c end
        end
    end
    return nil
end

-- PistenBully avec treuil (600 W, 800 W)
local function pbWinchModel(root)
    if not isPB(root) then return false end
    local n = tostring(root.contentName or vehicleName(root) or ""):lower():gsub("[^%w]", "")
    return n:match("w$") ~= nil or n:match("winch$") ~= nil
end

-- Treuil de la machine conduite. Sans « controls », réservé aux Prinoth (écran de bord, panneau).
local function getWinch(controls)
    if not RopeWinchComponent then return nil end
    local root = localVehicle()
    local w = findOnVehicle(root, RopeWinchComponent)
    if not w then return nil end
    if isPB(root) then
        if controls and pbWinchModel(root) then return w, true end
        return nil
    end
    if isPrinothName(modelOf(w)) or isPrinothName(vehicleName(root)) then return w end
end

-- Force réglée du treuil d'une PistenBully (lecture seule, pour Main Dashboard Display)
local function pbWinchSetting(root, component)
    if not component or root ~= localVehicle() or not pbWinchModel(root) then return nil end
    if findOnVehicle(root, RopeWinchComponent) ~= component then return nil end
    local e = W[component]
    return (e and e.factor) or 1
end

local origApplyForce = RopeWinchComponent and RopeWinchComponent._applyForce
if origApplyForce then
    RopeWinchComponent._applyForce = function(self)
        local w = W[self]
        local f = w and w.factor or 1
        if f == 1 then return origApplyForce(self) end
        local low, base = self._forceMin, self._forceMax
        if type(base) ~= "number" or type(low) ~= "number" then return origApplyForce(self) end
        self._forceMin, self._forceMax = low * f, base * f
        local ok, result = pcall(origApplyForce, self)
        self._forceMin, self._forceMax = low, base
        if not ok then error(result) end
        return result
    end
end

local function winchFactor(w) return (W[w] and W[w].factor) or 1 end

local function winchInfo(w)
    local len
    if w._ropeWinchId and RopeWinch and RopeWinch.getRopeLength then
        local ok, l = pcall(RopeWinch.getRopeLength, w._ropeWinchId)
        if ok then len = l end
    end
    return len
end

local function changeWinch(delta)
    local w = getWinch(true)
    if not w then return nil end
    local e = W[w] or {}
    W[w] = e
    local previous = e.factor
    e.factor = clamp(math.floor(((e.factor or 1) + delta) * 10 + 0.5) / 10, WINCH_MIN, WINCH_MAX)
    if w._ropeWinchId then
        local ok, err = pcall(w._applyForce, w)
        if not ok then
            e.factor = previous
            log("ERREUR force du treuil : " .. tostring(err))
            return nil
        end
    end
    return string.format("Force du treuil : %d %%", math.floor(e.factor * 100 + 0.5))
end

-- Compteur de tours du bras, heures de travail et réglage de force du treuil.
-- Gardés dans la sauvegarde du treuil (champs ajoutés à sa table de sauvegarde).
local TURN_SIGN = 1        -- +1 : un tour vers la droite ajoute 1 (sens à confirmer en jeu)
local TURN_MAX = 14
local CABLE_FULL_M = 1200

local function wstate(w)
    local e = W[w]
    if not e then e = {}; W[w] = e end
    return e
end

local function winchTensed(w) return (w._forceTarget or 0) > 0.5 end

local function winchAnchored(w)
    if type(w._isLogicallyAnchored) == "function" then
        local ok, r = pcall(w._isLogicallyAnchored, w)
        if ok then return r and true or false end
    end
    return w._anchorPointInstance ~= nil
end

local function trackWinch(w, dt)
    local e = wstate(w)
    local yaw = w._smoothArmYaw or w._winchRootYaw
    if type(yaw) == "number" then
        if e.lastYaw then
            local d = (yaw - e.lastYaw + 180) % 360 - 180
            if math.abs(d) < 90 then e.turnDeg = (e.turnDeg or 0) + d * TURN_SIGN end
        end
        e.lastYaw = yaw
    end
    if dt and dt > 0 and winchAnchored(w) and winchTensed(w) then
        e.workSec = (e.workSec or 0) + dt
    end
end

local function winchTurns(w)
    local t = ((W[w] and W[w].turnDeg) or 0) / 360
    return t >= 0 and math.floor(t) or -math.floor(-t)
end

local function winchHoursText(w)
    local h = ((W[w] and W[w].workSec) or 0) / 3600
    if h < 10 then return (string.format("%.1f h", h):gsub("%.", tr("dec"))) end
    return string.format("%d h", math.floor(h))
end


if RopeWinchComponent then
    local origSer = RopeWinchComponent.__postSerializeInstance
    if type(origSer) == "function" then
        RopeWinchComponent.__postSerializeInstance = function(self, tbl, ...)
            local r = origSer(self, tbl, ...)
            pcall(function()
                local e = W[self]
                if e and type(tbl) == "table" then
                    tbl.fraiseWorkSec = e.workSec
                    tbl.fraiseTurnDeg = e.turnDeg
                    tbl.fraiseForceFactor = e.factor
                end
            end)
            return r
        end
    end
    local origLoad = RopeWinchComponent.onLoadFromTable
    if type(origLoad) == "function" then
        RopeWinchComponent.onLoadFromTable = function(self, tbl, ...)
            local r = origLoad(self, tbl, ...)
            pcall(function()
                if type(tbl) ~= "table" then return end
                local e = wstate(self)
                if tonumber(tbl.fraiseWorkSec) then e.workSec = tonumber(tbl.fraiseWorkSec) end
                if tonumber(tbl.fraiseTurnDeg) then e.turnDeg = tonumber(tbl.fraiseTurnDeg) end
                if tonumber(tbl.fraiseForceFactor) then
                    e.factor = clamp(tonumber(tbl.fraiseForceFactor), WINCH_MIN, WINCH_MAX)
                end
            end)
            return r
        end
    end
end

-- ---------- Compteurs de la machine (heures moteur, kilomètres) ----------
-- Le jeu n'en a pas : on les compte nous-mêmes et on les garde dans la sauvegarde,
-- accrochés au composant d'usure de la machine (persistant).
local MACH = setmetatable({}, { __mode = "k" })
-- Depuis le hotfix du 22/12/2026, les propriétés des composants du jeu passent par leur
-- métatable : on les lit et on les écrit normalement (jamais rawget / rawset), sinon la
-- sauvegarde ne les voit pas. getProp sert aussi pour le son, plus bas.
local function getProp(o, k)
    if o == nil then return nil end
    local ok, v = pcall(function() return o[k] end)
    if ok then return v end
    return nil
end
local function setProp(o, k, v)
    pcall(function() o[k] = v end)
end
local function machineState(wear)
    local e = MACH[wear]
    if not e then
        -- valeurs relues de la sauvegarde (propriétés du composant d'usure)
        local sec, m
        sec, m = tonumber(getProp(wear, "pecMachineSec")), tonumber(getProp(wear, "pecMachineM"))
        e = { sec = sec or 0, m = m or 0 }
        MACH[wear] = e
    end
    return e
end
local function machineParts(root)
    local motor = VehicleMotorComponent and root:getComponentOfType(VehicleMotorComponent)
    local wear = VehicleWearComponent and root:getComponentOfType(VehicleWearComponent)
    return motor, wear
end
local function motorSpeedMs(motor)
    local ok, v = pcall(motor.getSpeed, motor)
    return (ok and type(v) == "number") and v or 0
end
local function trackMachine(dt)
    local root = localVehicle()
    if not valid(root) or not isPrinothName(vehicleName(root)) then return end
    local motor, wear = machineParts(root)
    if not motor or not wear then return end
    local e = machineState(wear)
    local okR, on = pcall(motor.isMotorRunning, motor)
    if okR and on then e.sec = e.sec + dt end
    e.m = e.m + math.abs(motorSpeedMs(motor)) * dt
    setProp(wear, "pecMachineSec", e.sec)
    setProp(wear, "pecMachineM", e.m)
end

if VehicleWearComponent then
    -- Le composant d'usure enregistre ses propriétés une par une : on y ajoute les nôtres.
    local okReg = false
    pcall(function()
        if SavegameUtil and SavegameUtil.registerPropertySerializer and SavegameUtil.serializeRaw then
            SavegameUtil.registerPropertySerializer(VehicleWearComponent, "pecMachineSec", SavegameUtil.serializeRaw)
            SavegameUtil.registerPropertySerializer(VehicleWearComponent, "pecMachineM", SavegameUtil.serializeRaw)
            okReg = true
        end
    end)
    if not okReg then log("compteurs de la machine : sauvegarde indisponible") end
end

-- Effet sur la conduite : SlopeTractionComponent n'utilise que « le treuil tire
-- ou non » (pente max = 100 % si oui, 75 % sinon). On interpole cette pente max
-- selon le réglage de force : 0 % = comme sans treuil, 100 % = comportement d'origine.
if SlopeTractionComponent then
    local function withWinchSlope(orig)
        return function(self, ...)
            local winch = rawget(self, "_ropeWinch")
            local f = winch and W[winch] and W[winch].factor
            local maxDeg, nwf = self._maxSlopeDeg, self._noWinchSlopeFactor
            if not f or f >= 1 or not maxDeg or not nwf then return orig(self, ...) end
            self._maxSlopeDeg = maxDeg * (nwf + (1 - nwf) * f)
            local res = packResults(pcall(orig, self, ...))
            self._maxSlopeDeg = maxDeg
            if not res[1] then error(res[2]) end
            return unpackResults(res, 2, res.n)
        end
    end
    for _, name in ipairs({ "_evaluateSlopeLimits", "_computeSlopeMaxSpeedScale" }) do
        if SlopeTractionComponent[name] then
            SlopeTractionComponent[name] = withWinchSlope(SlopeTractionComponent[name])
        end
    end
end

-- ---------- Raccourcis clavier ----------
-- Enregistrés dans la catégorie « Vehicle » : modifiables dans les réglages du jeu.

local KEYS = {
    { name = "Vehicle_Tiller_Shift_Left", key = "NumPadSeven", label = "keyShiftLeft" },
    { name = "Vehicle_Tiller_Shift_Center", key = "NumPadEight", label = "keyShiftCenter" },
    { name = "Vehicle_Tiller_Shift_Right", key = "NumPadNine", label = "keyShiftRight" },
    { name = "Vehicle_Tiller_Depth_Less", key = "Divide", label = "keyDepthLess" },
    { name = "Vehicle_Tiller_Depth_More", key = "Multiply", label = "keyDepthMore" },
    { name = "Vehicle_Tiller_Rotation_Speed", key = "Decimal", label = "keyRotation" },
    { name = "Vehicle_Tiller_Pressure_More", key = "I", label = "keyPressureMore" },
    { name = "Vehicle_Tiller_Pressure_Less", key = "M", label = "keyPressureLess" },
    { name = "Vehicle_Winch_Force_More", key = "U", label = "keyWinchMore" },
    { name = "Vehicle_Winch_Force_Less", key = "J", label = "keyWinchLess" },
}
local keysRegistered = false

local function registerKeys()
    if keysRegistered or not g_inputMapper then return end
    for _, k in ipairs(KEYS) do
        local ok, err = pcall(g_inputMapper.addKey, g_inputMapper, "Vehicle", k.name, k.key)
        if not ok then log("ERREUR touche " .. k.name .. " : " .. tostring(err)) end
    end
    keysRegistered = true
end

local function keyDown(name)
    local ok, down = pcall(g_inputMapper.getKeyDown, g_inputMapper, name)
    return ok and down
end

local function pollKeys()
    if not keysRegistered or not g_isHost or g_isClient then return end
    local pressed = {}
    local any = false
    for i, k in ipairs(KEYS) do
        pressed[i] = keyDown(k.name)
        any = any or pressed[i]
    end
    if not any then return end
    local msg
    if pressed[9] then msg = changeWinch(WINCH_STEP)
    elseif pressed[10] then msg = changeWinch(-WINCH_STEP) end
    if msg or not (pressed[1] or pressed[2] or pressed[3] or pressed[4] or pressed[5] or pressed[6] or pressed[7] or pressed[8]) then
        return
    end
    local c, pbRoot = getTiller(true)
    if c then
        local st = state(c)
        if pbRoot and not st.pbGeometry and (pressed[1] or pressed[2] or pressed[3]) then
            -- PistenBully : géométrie estimée. La longueur du bras de contact au sol n'est
            -- qu'une approximation du bras de la charnière (entre 1 et 2,5 m).
            local arm = tonumber(c._groundContactArmLengthM)
            st.pbGeometry = { arm = arm and clamp(arm, 1.0, 2.5) or 1.35,
                yawSign = -1, counterAxis = "z", counterSign = -1, rollGain = -1 }
        end
        if pressed[2] then msg = setOffset(c, 0)
        elseif pressed[1] then msg = setOffset(c, st.offset - STEP_M)
        elseif pressed[3] then msg = setOffset(c, st.offset + STEP_M)
        elseif pressed[4] then msg = changeGavage(c, GAVAGE_STEP_DEG)     -- / : moins profond
        elseif pressed[5] then msg = changeGavage(c, -GAVAGE_STEP_DEG)    -- * : plus profond
        elseif pressed[6] then msg = cycleRotation(c)
        elseif pressed[7] then msg = changeDepth(c, DEPTH_STEP_M)
        elseif pressed[8] then msg = changeDepth(c, -DEPTH_STEP_M) end
    end
end

-- Aides à l'écran (avec leur valeur), seulement dans la dameuse conduite par le joueur.
local origHints = TillerComponent.addFlapInputHints
TillerComponent.addFlapInputHints = function(self)
    origHints(self)
    if not keysRegistered or not g_GUI or self.requestedLift ~= ETillerLiftMode.down then return end
    local root = localVehicle()
    if not root then return end
    if isPB(root) then
        if getTiller(true) ~= self then return end
    elseif not isPrinothName(modelOf(self)) or rawget(self, "parentVehicle") ~= root then return end
    local st = S[self]
    pcall(function()
        -- Les valeurs sont dans le panneau : l'aide ne montre que les touches.
        if isLockedDown(self) and offsetAllowed(self) then
            g_GUI:addInputHint({ KEYS[1].name, KEYS[3].name }, tr("offset"))
            g_GUI:addInputHint({ KEYS[2].name }, tr("center"))
        end
        g_GUI:addInputHint({ KEYS[4].name, KEYS[5].name }, tr("depth"))
        g_GUI:addInputHint({ KEYS[6].name }, tr("rot"))
        g_GUI:addInputHint({ KEYS[7].name, KEYS[8].name }, tr("pressure"))
    end)
end

-- ---------- Panneau des outils (à côté des angles de la lame) ----------
-- WRS_BladeHUD affiche une grille de petits widgets (icône + valeur). On y ajoute
-- une ligne pour la fraise (profondeur, gavage, rotation) et une pour le treuil.

-- Chemins essayés pour lire un PNG du mod, dans cet ordre ; on garde celui qui marche.
-- Selon les installations, le jeu n'accepte que le chemin avec ou sans barre finale.
local PATHS = {
    function(f) return "Mods/PrinothExtendedControls/" .. f .. ".png/" end,
    function(f) return "Mods/PrinothExtendedControls/" .. f .. ".png" end,
    function(f) return (("Mods\\PrinothExtendedControls\\" .. f .. ".png"):gsub("/", "\\")) end,
}
local pathIndex = 1

local function tryPath(i, file)
    local ok, tex = pcall(Texture2D.loadFromFile, PATHS[i](file))
    if ok then return tex end
    return nil, tex
end

local loadFailLogged = false
local function loadFile(file)
    local tex, err = tryPath(pathIndex, file)
    if tex then return tex end
    for i = 1, #PATHS do
        if i ~= pathIndex then
            tex = tryPath(i, file)
            if tex then pathIndex = i; return tex end
        end
    end
    if not loadFailLogged then
        loadFailLogged = true
        log("Images du dossier icons introuvables (" .. #PATHS .. " chemins essayés, ex. "
            .. PATHS[1](file) .. ")" .. (err and (" : " .. tostring(err)) or ""))
    end
    return nil
end

-- Textures du mod, gardées en cache et rechargées si le moteur les a libérées.
local TEX = {}
local function loadTex(file)
    local t = TEX[file]
    if t ~= nil and t ~= false and Object and Object.isValid then
        local ok, v = pcall(Object.isValid, t)
        if ok and not v then t = nil end
    end
    if t == nil then
        t = loadFile(file) or false
        TEX[file] = t
    end
    return t or nil
end

-- Images de jauge (cercles), une table par nom pour garder la même identité.
local GAUGES = {}
local function gauge(name)
    local g = GAUGES[name]
    if not g then g = { file = "icons/jauges/" .. name }; GAUGES[name] = g end
    return g
end

local ICONS
local function pickIcons()
    if ICONS then return ICONS end
    local I = WRS_RadialSelectionIcons or {}
    local default = WRS_BladeHUD and WRS_BladeHUD.DEFAULT_CONSTRAINT_ICON
    local names = {}
    pcall(function()
        for k, v in pairs(I) do
            if type(k) == "string" and type(v) == "string" and k ~= "textureRoot" then names[#names + 1] = k end
        end
    end)
    table.sort(names)
    local function find(...)
        for _, p in ipairs({ ... }) do
            for _, k in ipairs(names) do
                if k:lower():find(p, 1, true) then return I[k] end
            end
        end
        return default
    end
    -- Icônes personnalisées du mod (PNG dans le dossier icons), icônes du jeu en secours.
    local function custom(file, fallback)
        local icon = { file = "icons/" .. file }
        if loadTex(icon.file) then return icon end
        return fallback
    end
    -- Les autres cases utilisent les jauges (icons/jauges) ; seules les deux icônes
    -- d'articulation viennent directement du dossier icons.
    ICONS = {
        artLock = custom("articulation_verrouillee", find("tillerstatelocked", "tiller")),
        artFree = custom("articulation_libre", find("tillerstatefree", "tiller")),
    }
    return ICONS
end

-- Deux façons d'afficher les cases :
--  * "cadre" : une grille ajoutée DANS le cadre flou du panneau des outils, à côté
--    des angles de la lame (le cadre s'agrandit et garde son fond flou) ;
--  * "libre" (secours) : cases posées dans le canevas du HUD, à gauche du cadre.
local CELL_W, CELL_H, CELL_GAP = 100, 34, 4
local NCOLS = 5
-- Grille du cadre : colonnes de ~60 px (largeur fixe des cases du jeu). Chaque case est
-- décalée visuellement vers la droite pour obtenir un pas de VIS_PITCH px ; une case
-- invisible en colonne SPAN-1 réserve la place jusqu'au bout du dernier texte.
local GRID_CELL_PX = 60
local VIS_PITCH = 95
local LEAD_GAP = 14        -- espace entre la colonne « distance au sol » du jeu et nos cases
local ICON_SCALE = 1.3     -- agrandissement des cercles (n'affecte pas la disposition)
local TEXT_SHIFT = 4       -- recul du texte pour laisser la place à l'icône agrandie
local LAST_TEXT_W = 85     -- largeur réservée à la dernière case (icône + texte)
local SPAN = math.ceil((LEAD_GAP + (NCOLS - 1) * VIS_PITCH + LAST_TEXT_W) / GRID_CELL_PX)

local transErrLogged = false
local function styleCell(w, dx)
    if not Vector2 then return end
    local function idOf(x) return type(x) == "table" and x.id or x end
    if dx and dx ~= 0 then
        local okT, errT = pcall(Widget.setTranslation, w.id, Vector2:new(dx, 0))
        if not okT and not transErrLogged then transErrLogged = true; log("Cases : décalage impossible : " .. tostring(errT)) end
    end
    pcall(Widget.setScale, idOf(w.bladeImage), Vector2:new(ICON_SCALE, ICON_SCALE))
    pcall(Widget.setTranslation, idOf(w.bladeDegrees), Vector2:new(TEXT_SHIFT, 0))
end
local P = { canvas = nil, cells = {}, visible = false, anchor = nil, idle = 0,
            mode = nil, grid = nil }

local COLLAPSED = (ESlateVisibility and ESlateVisibility.Collapsed) or false

-- Quand on recharge une partie sans quitter le jeu, le HUD est recréé : tous nos
-- éléments (cadre, grille, cases) pointent alors vers des widgets détruits.
-- On repart de zéro dès qu'une nouvelle instance du HUD apparaît.
local function resetPanel(game)
    P.game = game
    P.canvas, P.cells, P.visible, P.anchor, P.idle = nil, {}, false, nil, 0
    P.mode, P.grid, P.gridSrc, P.frame = nil, nil, nil, nil
    P.frameOrig, P.frameKey, P.frameLogged, P.error = nil, nil, nil, nil
end

local function setCell(cell, icon, text)
    if not cell.shown then Widget.setVisibility(cell.w.id, true); cell.shown = true end
    if icon == false and cell.icon ~= false then
        pcall(Widget.setVisibility, cell.w.bladeImage, COLLAPSED)
        cell.icon, cell.text = false, nil
    end
    if icon and cell.icon ~= icon then
        if type(icon) == "table" and icon.file then
            local tex = loadTex(icon.file)
            if tex then Image.setImageFromObject(cell.w.bladeImage, tex) end
        else
            cell.w:setDisplayData(icon, 0)
        end
        cell.icon, cell.text = icon, nil
    end
    if cell.text ~= text then
        TextBlock.setText(cell.w.bladeDegrees, text)
        cell.text = text
    end
end

local function hideCell(cell)
    if cell and cell.shown ~= false then
        Widget.setVisibility(cell.w.id, P.mode == "cadre" and COLLAPSED or false)
        cell.shown = false
    end
end

-- ---- Mode "cadre" ----

local function childrenOf(id)
    local ok, ch = pcall(PanelWidget.getChildren, id)
    if not ok or type(ch) ~= "table" then return {} end
    local out = {}
    for _, c in pairs(ch) do out[#out + 1] = type(c) == "table" and c.id or c end
    return out
end

-- Chemin (liste d'identifiants) du cadre jusqu'au conteneur qui porte le panneau de la lame.
local function findPath(root, target, depth, path)
    depth = depth or 0
    path = path or { root }
    if depth > 6 then return nil end
    for _, cid in ipairs(childrenOf(root)) do
        if cid == target then return path end
        path[#path + 1] = cid
        local r = findPath(cid, target, depth + 1, path)
        if r then return r end
        path[#path] = nil
    end
    return nil
end

local function contains(list, id)
    for _, v in ipairs(list) do if v == id then return true end end
    return false
end

local function setupFrameGrid(game, blade)
    local frame = rawget(game, "attachmentPanelHUD")
    if not frame then return false, "cadre introuvable" end
    local path = findPath(frame, blade.id)
    if not path then return false, "panneau de la lame introuvable dans le cadre (lame " .. tostring(blade.id) .. ")" end
    local row = path[#path]
    if #childrenOf(row) < 2 then return false, "le conteneur de la lame n'accepte qu'un élément" end
    local path = "/WRS3_Core/10_UI/GameHUD/WBP_WRS_BladeHUD.WBP_WRS_BladeHUD"
    local okC, inst = pcall(Widget.createWidgetInMemory, path)
    if not okC or inst == nil then return false, "création de la grille : " .. tostring(inst) end
    if type(inst) ~= "table" then inst = { id = inst } end
    if not inst.id then return false, "création de la grille : pas d'identifiant" end
    local grid = rawget(inst, "uniformGridPanel")
    if not grid then
        local okG, g = pcall(Widget.getChild, inst.id, "UniformGridPanel")
        grid = okG and g or nil
    end
    if not grid then return false, "grille interne introuvable" end
    inst.uniformGridPanel = grid
    -- Le modèle de case présent dans le plan ne doit pas prendre de place.
    pcall(function()
        local t = rawget(inst, "template") or Widget.getChild(inst.id, "WBP_WRS_BladeTemplate")
        if t then Widget.setVisibility(type(t) == "table" and t.id or t, COLLAPSED) end
    end)
    local before = #childrenOf(row)
    local okA, res = pcall(PanelWidget.addChild, row, inst.id)
    if not okA then return false, "ajout dans le cadre : " .. tostring(res) end
    local after = childrenOf(row)
    if #after <= before and not contains(after, inst.id) then
        return false, "la grille n'apparaît pas dans la rangée après ajout"
    end
    -- PanelWidget.addChild insère une COPIE de l'élément donné (le jeu s'en sert ainsi
    -- avec ses modèles) : c'est cette copie, renvoyée par l'appel, qu'il faut remplir.
    local cid = type(res) == "table" and res.id or res
    if cid == nil then return false, "l'ajout n'a pas renvoyé l'élément créé" end
    local okG2, g2 = pcall(Widget.getChild, cid, "UniformGridPanel")
    if not okG2 or not g2 then return false, "grille introuvable dans la copie ajoutée" end
    pcall(function()
        local t = Widget.getChild(cid, "WBP_WRS_BladeTemplate")
        if t then Widget.setVisibility(type(t) == "table" and t.id or t, COLLAPSED) end
    end)
    pcall(Widget.setVisibility, cid, true)
    P.grid = { id = cid, uniformGridPanel = g2 }
    P.gridSrc = inst
    -- Le jeu remplit tous ses panneaux de lame avec les angles : on retire notre modèle
    -- de sa liste et on vide la grille de tout ce qu'il a pu y mettre.
    pcall(function() if type(inst.unregister) == "function" then inst:unregister() end end)
    pcall(PanelWidget.clearChildren, g2)
    -- Case invisible (qui garde sa place) en fin de ligne : le texte de la dernière
    -- case déborde à droite et doit rester dans le cadre.
    pcall(function()
        local sp = Widget.createWidgetInMemory(WRS_BladeTemplate.getBlueprintFilename())
        PanelWidget.addChildToUniformGrid(g2, sp.id, 0, SPAN - 1)
        Widget.setVisibility(sp.id, (ESlateVisibility and ESlateVisibility.Hidden) or false)
    end)
    P.frame = frame
    local okO, a, b, c2, d = pcall(Widget.getCanvasSlotOffsets, frame)
    if okO and type(a) == "number" and type(c2) == "number" then
        P.frameOrig = { a, b, c2, d }
    end
    return true
end

local function makeGridCell(row, col)
    local okW, w = pcall(Widget.createWidgetInMemory, WRS_BladeTemplate.getBlueprintFilename())
    if not okW or type(w) ~= "table" or not w.id then
        log("ERREUR création d'une case : " .. tostring(w)); return nil
    end
    local okA, err = pcall(PanelWidget.addChildToUniformGrid, P.grid.uniformGridPanel, w.id, row, col)
    if not okA then log("ERREUR ajout d'une case : " .. tostring(err)); return nil end
    local cell = { w = w, row = row, col = col }
    styleCell(w, LEAD_GAP + col * (VIS_PITCH - GRID_CELL_PX))
    return cell
end


-- ---- Mode "libre" (secours) ----

local function ensureCanvas()
    if P.canvas then return P.canvas end
    local game = WRS_GameHUD and WRS_GameHUD._fraiseLastInstance
    if not game then return nil end
    local ok, canvas = pcall(Widget.getChild, game.id, "CanvasPanel_Main")
    if not ok or not canvas then return nil end
    P.canvas = canvas
    return canvas
end

local function placeCell(cell)
    if P.mode ~= "libre" or not P.anchor then return end
    local x = P.anchor.x - (NCOLS - cell.col) * (CELL_W + CELL_GAP) - 36
    local y = P.anchor.y + cell.row * (CELL_H + CELL_GAP)
    local key = x .. ":" .. y
    if cell.placed ~= key then
        pcall(Widget.setCanvasSlotOffsets, cell.w.id, x, y, CELL_W, CELL_H)
        cell.placed = key
    end
end

local function makeFreeCell(row, col)
    if not ensureCanvas() then return nil end
    local ok, w = pcall(Widget.createWidgetInUI, WRS_BladeTemplate.getBlueprintFilename(), P.canvas)
    if not ok or type(w) ~= "table" or not w.id then
        log("ERREUR création d'une case : " .. tostring(w)); return nil
    end
    local cell = { w = w, row = row, col = col }
    styleCell(w, 0)
    placeCell(cell)
    return cell
end

local function updateAnchor(blade)
    local ok, pos = pcall(Widget.getLeftTopViewportPosition, blade.id)
    if not ok or type(pos) ~= "table" or not pos.x then return end
    local dpi = 1
    pcall(function() dpi = Widget.getDPIScale() or 1 end)
    if dpi <= 0 then dpi = 1 end
    local a = { x = math.floor(pos.x / dpi + 0.5), y = math.floor(pos.y / dpi + 0.5) }
    if a.x == 0 and a.y == 0 then return end   -- pas encore mis en page
    if not P.anchor or P.anchor.x ~= a.x or P.anchor.y ~= a.y then
        P.anchor = a
        for _, cell in pairs(P.cells) do placeCell(cell) end
    end
end

-- Le cadre flou garde sa taille d'origine : on l'élargit nous-mêmes (vers la gauche,
-- il est ancré en bas à droite) d'après la place réellement prise par nos cases.

local function setFrameSize(w, h)
    local o = P.frameOrig
    if not o or not P.frame then return end
    w, h = math.floor(w + 0.5), math.floor(h + 0.5)
    local key = w .. "x" .. h
    if P.frameKey == key then return end
    P.frameKey = key
    local ok, err = pcall(Widget.setCanvasSlotOffsets, P.frame, o[1], o[2], w, h)
    if not ok and tostring(err):find("not valid", 1, true) then
        P.frame = nil   -- HUD déjà détruit (fermeture du jeu / retour au menu) : rien à faire
        return
    end
    if not ok and not P.frameLogged then
        P.frameLogged = true
        log("ERREUR taille du cadre flou " .. key .. " : " .. tostring(err))
    end
end

-- Taille fixe (pas de mesure : la grille s'étire avec le cadre, mesurer créait une boucle).
-- Une case du jeu fait ~60 px ; chaque case occupe 2 colonnes (case + colonne vide
-- pour le texte qui déborde), d'où (2 x NCOLS - 1) colonnes.
local function resizeFrame(rows)
    local o = P.frameOrig
    if not o then return end
    local w = o[3] + SPAN * GRID_CELL_PX + 16
    local h = o[4]   -- hauteur d'origine : le cadre ne doit pas monter sur l'aide des touches
    setFrameSize(w, h)
end

local function restoreFrame()
    local o = P.frameOrig
    if o then setFrameSize(o[3], o[4]) end
end

-- ---- Commun ----


local function chooseMode(blade)
    if P.mode then return P.mode end
    local game = WRS_GameHUD and WRS_GameHUD._fraiseLastInstance
    if not game then return nil end
    local ok, res, why = pcall(setupFrameGrid, game, blade)
    if ok and res then
        P.mode = "cadre"
    else
        P.mode = "libre"
        log("Panneau : mode libre (sans fond flou) — " .. tostring(ok and why or res))
    end
    return P.mode
end

local function setPanelVisible(v)
    if P.visible == v then return end
    P.visible = v
    if P.grid then pcall(Widget.setVisibility, P.grid.id, v and true or COLLAPSED) end
    if not v then restoreFrame() end
    if not v then
        for _, cell in pairs(P.cells) do hideCell(cell) end
    end
end

-- Vue du joueur : le jeu note sur le siège si la caméra active est extérieure
-- (emplacement de caméra 1 = vue cabine). Sans information, on considère la vue extérieure.
local function isExteriorView()
    local ext = true
    pcall(function()
        local seat = VehicleSeat and (VehicleSeat.getLocalPlayerSeat and VehicleSeat.getLocalPlayerSeat()
            or rawget(VehicleSeat, "_localPlayerSeat"))
        if seat and seat.isExteriorCamera ~= nil then ext = seat.isExteriorCamera and true or false end
    end)
    return ext
end

local function updateExtraCells(blade)
    if not WRS_BladeTemplate or not chooseMode(blade) then return end
    P.idle = 0
    -- en vue cabine, les infos sont sur l'écran de bord : pas de panneau dans le HUD
    if not isExteriorView() then setPanelVisible(false); return end
    local c, w = getTiller(), getWinch()
    if not c and not w then setPanelVisible(false); return end
    if P.mode == "libre" then updateAnchor(blade) end
    setPanelVisible(true)
    local cells = P.cells
    local icons = pickIcons()
    local function put(key, row, col, icon, text)
        if not cells[key] then
            cells[key] = (P.mode == "cadre" and makeGridCell or makeFreeCell)(row, col)
        end
        if cells[key] then setCell(cells[key], icon, text) end
    end
    if c then
        local st = S[c]
        local function step20(f) return math.floor(clamp(f, 0, 1) * 20 + 0.5) * 5 end
        local depthF = (st and st.depthDelta or 0) / DEPTH_MAX_M
        local gavF = profFraction(st)
        local rotP = math.floor((st and st.rotFactor or 1) * 4 + 0.5) * 25          -- 50 à 100
        rotP = math.max(0, math.min(100, rotP))
        put("depth", 0, 0, gauge(string.format("profondeur_%03d", step20(gavF))), gavageText(st))
        put("rot", 0, 1, gauge(string.format("rotation_%03d", rotP)), rotText(st))
        put("gavage", 0, 2, gauge(string.format("gavage_%03d", step20(depthF))), depthText(st))
        -- Chambre à neige : pas de réglage dans le jeu, affichée à 50 %.
        put("chamber", 0, 4, gauge("chambre_050"), "50 %")
        local yaw = rawget(c, "_activeYaw") or c.requestedYaw
        if yaw == ETillerYawMode.center then
            local off = st and st.offset or 0
            put("art", 0, 3, icons.artLock, math.abs(off) < 0.001 and tr("centered")
                or string.format("%d cm %s", math.floor(math.abs(off) * 100 + 0.5), off > 0 and tr("right") or tr("left")))
        else
            put("art", 0, 3, icons.artFree, tr("floating"))
        end
    else
        hideCell(cells.depth); hideCell(cells.gavage); hideCell(cells.rot); hideCell(cells.art); hideCell(cells.chamber)
    end
    if w then
        local len = winchInfo(w)
        local function step20(f) return math.floor(clamp(f, 0, 1) * 20 + 0.5) * 5 end
        local eff = winchFactor(w)   -- 1er cercle : force réglée (touches U/J)
        put("effort", 1, 0, gauge(string.format("effort_%03d", step20(eff))),
            string.format("%d %%", math.floor(eff * 100 + 0.5)))
        put("rope", 1, 1, gauge(string.format("cable_%03d", step20((len or 0) / CABLE_FULL_M))),
            len and string.format("%d m", math.floor(len + 0.5)) or "-")
        local n = winchTurns(w)
        local nc = math.min(math.abs(n), TURN_MAX)
        put("turns", 1, 2, gauge(n >= 0 and string.format("tours_d%02d", nc) or string.format("tours_g%02d", nc)),
            string.format("%d / %d", n, TURN_MAX))
        -- A = automatique (réglages par défaut), M = manuel (un réglage modifié).
        local auto = math.abs(winchFactor(w) - 1) < 0.001
        put("mode", 1, 3, false, (auto and "A" or "M") .. "   " .. winchHoursText(w))
    else
        for _, k in ipairs({ "effort", "rope", "turns", "mode" }) do hideCell(cells[k]) end
    end
    if P.mode == "cadre" then
        resizeFrame((c and 1 or 0) + (w and 1 or 0))
    end
end

-- Masque le panneau quand le panneau des outils n'est plus mis à jour (sortie du véhicule…).
local function panelIdle(dt)
    if not P.visible then return end
    P.idle = P.idle + dt
    if P.idle > 0.3 then setPanelVisible(false) end
end

if WRS_GameHUD and WRS_GameHUD.updateDrivingHUD then
    local origGameHUD = WRS_GameHUD.updateDrivingHUD
    -- Correctif du jeu : le panneau de la lame ne cherche la lame qu'au moment où l'on
    -- monte dans la machine. Au chargement d'une sauvegarde, l'outil n'est pas encore
    -- attelé à cet instant : le panneau reste vide jusqu'à ce qu'on descende et remonte.
    -- On revérifie donc régulièrement et on relance le panneau si la lame a changé.
    local bladeCheckT = 0
    local function refreshBladePanel(self, dt, current)
        bladeCheckT = bladeCheckT + (tonumber(dt) or 0)
        if bladeCheckT < 0.5 then return end
        bladeCheckT = 0
        local vehicle = rawget(self, "_boundVehicle")
        if vehicle == nil or vehicle ~= current then return end   -- la machine liée est celle conduite
        if vehicle == nil or not WRS_BladeHUD or not WRS_BladeHUD.findBladeComponent then return end
        local hud = self.getBladeHUD and self:getBladeHUD()
        if not hud or hud == P.gridSrc then return end
        local found = WRS_BladeHUD.findBladeComponent(vehicle)
        if found ~= hud.bladeComponent then
            hud:setVehicle(vehicle)
        end
    end
    -- signature du jeu : updateDrivingHUD(self, cab, dt, vehicle)
    WRS_GameHUD.updateDrivingHUD = function(self, cab, dt, vehicle, ...)
        WRS_GameHUD._fraiseLastInstance = self
        if P.game ~= self then resetPanel(self) end
        local r = origGameHUD(self, cab, dt, vehicle, ...)
        local ok, err = pcall(refreshBladePanel, self, dt, vehicle)
        if not ok and not P.bladeFixErr then
            P.bladeFixErr = true
            log("ERREUR relance du panneau de la lame : " .. tostring(err))
        end
        return r
    end
end

if WRS_BladeHUD then
    for _, fname in ipairs({ "setVehicle", "clearVehicle", "rebuildBladeWidgets", "clearBladeWidgets",
        "initDistanceSurface", "updateDistanceSurface" }) do
        local orig = WRS_BladeHUD[fname]
        if type(orig) == "function" then
            WRS_BladeHUD[fname] = function(self, ...)
                if P.gridSrc and self == P.gridSrc then return end   -- notre grille : on n'y touche pas
                return orig(self, ...)
            end
        end
    end
    local origUpdateHUD = WRS_BladeHUD.updateDrivingHUD
    WRS_BladeHUD.updateDrivingHUD = function(self, dt)
        if P.gridSrc and self == P.gridSrc then return end   -- notre modèle de grille : rien à faire
        origUpdateHUD(self, dt)
        WRS_BladeHUD._fraiseLastInstance = self
        if self.bladeComponent == nil then return end
        local ok, err = pcall(updateExtraCells, self)
        if not ok and not P.error then
            P.error = true
            log("ERREUR panneau HUD : " .. tostring(err))
        end
    end
end

local function addWinchHints()
    if not keysRegistered or not g_GUI or not getWinch(true) then return end
    g_GUI:addInputHint({ KEYS[9].name, KEYS[10].name }, tr("winch"))
end

-- ---------- Enregistrement ----------

local listener = {}
function listener:onStartGame() registerKeys() end
function listener:update(dt)
    CLOCK = CLOCK + (dt or 0)
    if not keysRegistered then registerKeys() end
    pcall(pollKeys)
    pcall(addWinchHints)
    pcall(panelIdle, dt or 0)
    -- Secours : la mise à jour de la fraise peut être suspendue quand elle
    -- n'est pas l'outil sélectionné ; on réapplique l'os d'attache d'ici aussi.
    if g_isHost then
        pcall(function()
            local c = getTiller(true)
            if c and S[c] then
                pumpSocket(c, dt or 0)
                refreshSocket(c)
            end
        end)
    end
    if dt and dt > 0 and not g_isLoading and not (GameplayStatics and GameplayStatics.getIsPaused()) then
        pcall(function()
            local w = getWinch()
            if w then trackWinch(w, dt) end
        end)
        if g_isHost then pcall(trackMachine, dt) end
        if P.trackSound then
            local okS, eS = pcall(P.trackSound, dt)
            if not okS and P.soundErr ~= tostring(eS) then
                P.soundErr = tostring(eS)
                log("ERREUR son : " .. P.soundErr)
            end
        end
        if P.trySettings and P.trySettings() then P.trySettings = nil end
    end
end
function listener:onEndSession()
    for k in pairs(S) do S[k] = nil end
end

-- Compteurs et état de la machine pour l'écran de bord (Dashboard.lua).
function PEC_getMachineDash()
    local root = localVehicle()
    if not valid(root) then return nil end
    local motor, wear = machineParts(root)
    if not motor then return nil end
    local e = (wear and MACH[wear]) or { sec = 0, m = 0 }
    local kmh = math.abs(motorSpeedMs(motor)) * 3.6
    local okP, parked = pcall(motor.isParkingBrakeEngaged, motor)
    return {
        hours = e.sec / 3600, km = e.m / 1000, kmh = kmh,
        parked = okP and parked == true, neutral = kmh <= 0.2,
        dec = tr("dec"),
    }
end

-- Valeurs de la fraise pour l'écran de bord (Dashboard.lua), nil sans fraise.
-- Mêmes valeurs que les jauges du panneau des outils.
local function dashboardTillerValues(c)
    if not c then return nil end
    local st = S[c]
    local function cap(t) return (t:gsub("^%l", string.upper)) end
    local r = {
        prof = profFraction(st), profText = gavageText(st),
        rot = clamp(st and st.rotFactor or 1, 0, 1), rotText = rotText(st),
        gav = clamp((st and st.depthDelta or 0) / DEPTH_MAX_M, 0, 1), gavText = depthText(st),
        chamber = 0.5, chamberText = "50 %",
    }
    r.lowered = ETillerLiftMode ~= nil and c.requestedLift == ETillerLiftMode.down
    -- ailerons de la fraise (baissés = true), gauche et droite indépendants
    pcall(function()
        r.flapLeft = c:isFlapDown(TillerComponent.FLAP_LEFT_MAPPING) == true
        r.flapRight = c:isFlapDown(TillerComponent.FLAP_RIGHT_MAPPING) == true
    end)
    local yaw = rawget(c, "_activeYaw") or c.requestedYaw
    if yaw == ETillerYawMode.center then
        local off = st and st.offset or 0
        r.artLocked = true
        r.art = clamp(math.abs(off) / MAX_OFFSET_M, 0, 1)
        r.artLeft = off < 0
        r.artText = math.abs(off) < 0.001 and cap(tr("centered"))
            or string.format("%d cm %s", math.floor(math.abs(off) * 100 + 0.5), off > 0 and tr("right") or tr("left"))
    else
        r.artLocked, r.art, r.artLeft, r.artText = false, 0, false, cap(tr("floating"))
    end
    return r
end

function PEC_getTillerDash()
    return dashboardTillerValues(getTiller())
end

-- ---------- Lecture pour le mod « Main Dashboard Display » (PistenBully) ----------
-- Fonctions en lecture seule : elles ne créent aucun état et ne changent aucun réglage.
local function pbReadTiller(root, c)
    if not root or not c or root ~= localVehicle() then return nil end
    if not isPB(root) then return nil end
    local associated = root:getComponentOfType(TillerComponent) == c
    for _, v in ipairs(g_vehicleManager:getRegisteredVehicles()) do
        if valid(v) and (v == root or v:getParentVehicle() == root) and v:getComponentOfType(TillerComponent) == c then
            associated = true
            break
        end
    end
    if not associated then return nil end
    local r = dashboardTillerValues(c)
    if not r then return nil end
    r.component = c
    r.contactDepthM = c._contactDepthM
    r.groundContact = c.hasGroundContact
    r.yawMode = c.requestedYaw
    r.targetDepthM = c.settings and c.settings.groundContactTargetDepthM
    -- Fraise jamais réglée avec le mod : on préfère les valeurs réelles du jeu aux valeurs neutres.
    local st = S[c]
    local f = c._rotatingBoneSpeedFactor
    if not (st and st.rotFactor) and type(f) == "number" and f >= 0 and f <= 1 then r.rot = f end
    local settings = c.settings or {}
    -- La profondeur reste celle du réglage (50 % d'origine) : la mesure brute du jeu
    -- varie sans cesse et se lisait comme un réglage qui bouge tout seul.
    if not (st and st.pbGeometry) and (c.slopeContourPct or settings.slopeContourPct) then r.art = nil end
    if c.snowFlapPct or settings.snowFlapPct then r.chamber = nil end
    local pressure = c.pressurePct or settings.pressurePct
    if not (st and st.depthDelta) and type(pressure) == "number" then r.gav = nil end
    return r
end
local function exposePBRead()
    if Console then
        Console._pb_pec_tiller_v1 = pbReadTiller
        Console._pb_pec_winch_v1 = pbWinchSetting
    end
    if type(RopeWinchComponent) == "table" then RopeWinchComponent.pbReadWinchV1 = pbWinchSetting end
    if TillerComponent then TillerComponent.pbReadDashboardV1 = pbReadTiller end
end
exposePBRead()
EventManager.addModListener({ onStartGame = exposePBRead, firstUpdate = exposePBRead, onBeginSession = exposePBRead })

-- Valeurs du treuil pour l'écran de bord (Dashboard.lua), nil sans treuil.
function PEC_getWinchDash()
    local w = getWinch()
    if not w then return nil end
    local len = winchInfo(w)
    local eff = winchFactor(w)
    return {
        effort = eff,                                   -- force réglée (0..1)
        effortText = string.format("%d %%", math.floor(eff * 100 + 0.5)),
        cable = len and clamp(len / CABLE_FULL_M, 0, 1) or 0,
        cableText = len and string.format("%d m", math.floor(len + 0.5)) or "-",
        turns = winchTurns(w),
        turnsMax = TURN_MAX,
        mode = math.abs(eff - 1) < 0.001 and "A" or "M",
        hours = winchHoursText(w),
    }
end

EventManager.addModListener(listener)
-- ---------- Sons des Prinoth et des PistenBully ----------
-- Le volume se règle avec les curseurs du menu Paramètres > Audio (100 % = volume d'origine
-- du jeu), trois pour les Prinoth et trois pour les Kässbohrer PistenBully. Les valeurs
-- ci-dessous sont des rapports à l'intérieur de chaque curseur (1 = suit le curseur tel
-- quel) : par exemple idleHigh = 0.5 rend le haut régime deux fois plus discret que le reste
-- du moteur. Les autres machines ne sont pas concernées.
-- Moteur : trois groupes de couches, chacune entre minVolume et maxVolume :
--   idle     : ralenti (0,2 -> 0,5), joue tout le temps, sa hauteur monte avec le régime
--   idleHigh : 2e couche du ralenti, ajoutée à haut régime (1400 -> 1800 tr/min)
--   load     : moteur en charge (0,2 -> 0,5)       run : moteur en roulage (0,2 -> 0,25)
-- boost   : volume du haut-parleur du moteur (moteur + chenilles + démarrage / arrêt)
-- tracks  : chenilles et neige (0 -> 2), chenilles sur route / gravier (0 -> 1)
-- beep    : bip de recul (joué automatiquement en marche arrière)
-- beepFwd : bip de marche avant (commande « sirène » du jeu, Espace par défaut)
-- horn    : klaxon (commande « klaxon » du jeu)
local SOUND = { idle = 1.0, idleHigh = 1.0, load = 1.0, run = 1.0, boost = 1.0, tracks = 1.0, beep = 1.0, beepFwd = 1.0, horn = 1.0 }
-- Position par défaut des curseurs (en %) : moteur, chenilles, bips et klaxon.
local SOUND_DEFAULT = {
    prinoth = { engine = 400, tracks = 200, signals = 400 },
    pb = { engine = 100, tracks = 100, signals = 100 },
}

-- Curseurs du menu Paramètres > Audio (100 % = volume d'origine du jeu), par famille de machines
local VOL = {}
for fam, def in pairs(SOUND_DEFAULT) do
    VOL[fam] = { engine = def.engine / 100, tracks = def.tracks / 100, signals = def.signals / 100 }
end
local function gainOf(key, fam)
    local base, v = SOUND[key] or 1, VOL[fam] or VOL.prinoth
    if key == "tracks" then return base * v.tracks end
    if key == "beep" or key == "beepFwd" or key == "horn" then return base * v.signals end
    if key == "boost" then return base end
    return base * v.engine   -- idle, idleHigh, load, run
end

-- Famille d'une machine pour le son : « prinoth », « pb » (Kässbohrer PistenBully) ou nil
local function soundFamily(vehicle)
    if isPrinothName(vehicleName(vehicle)) then return "prinoth" end
    if isPB(vehicle) then return "pb" end
    return nil
end

local function scaleLayers(layers, gain, highGain)
    if type(layers) ~= "table" then return end
    for _, layer in ipairs(layers) do
        if type(layer) == "table" then
            local g = (highGain and layer.minFadeInRpm ~= nil) and highGain or gain
            if not layer._pecBase then
                layer._pecBase = { tonumber(layer.minVolume) or 0, tonumber(layer.maxVolume) or 1 }
            end
            layer.minVolume = layer._pecBase[1] * g
            layer.maxVolume = layer._pecBase[2] * g
        end
    end
end

local function volumeFn()
    if not AudioComponent then return nil end
    return type(AudioComponent.setVolumeMultiplier) == "function" and AudioComponent.setVolumeMultiplier or nil
end


-- Les nouveaux volumes ne s'appliquent qu'au redémarrage du son du moteur. On note les
-- composants audio relancés depuis le réglage (LIVE) et ceux que le jeu a coupés (OFF).
local SOUND_LIVE, SOUND_OFF = {}, {}

-- Relance = ce que fait le joueur à la main : le son du moteur est coupé puis rallumé
-- 0,5 s plus tard (fonction du jeu setIsMotorOn), avec les bruits d'arrêt et de démarrage
-- (sans eux, les volumes ne s'appliquaient pas). Seule la vibration de la manette est
-- neutralisée ; le vrai moteur de la machine n'est pas touché, seul son son l'est.
local SOUND_RESTART = {}
local function quietCall(ac, on)
    local ff = Input and Input.playForceFeedbackAsset
    if ff then Input.playForceFeedbackAsset = function() end end
    local ok, err = pcall(ac.setIsMotorOn, ac, on, true)
    if ff then Input.playForceFeedbackAsset = ff end
    if not ok then log("ERREUR relance du son du moteur : " .. tostring(err)) end
    return ok
end
local function motorReallyRunning(ac)
    local on = true
    pcall(function()
        local m = VehicleMotorComponent and ac.vehicle:getComponentOfType(VehicleMotorComponent)
        if m then on = m:isMotorRunning() and true or false end
    end)
    return on
end
local function restartEngineSound(ac, ids)
    for _, job in ipairs(SOUND_RESTART) do if job.ac == ac then return end end
    for id in pairs(ids) do SOUND_LIVE[id] = true end
    if quietCall(ac, false) then
        SOUND_RESTART[#SOUND_RESTART + 1] = { ac = ac, t = 0.5 }
    end
end
local function stepEngineRestarts(dt)
    for i = #SOUND_RESTART, 1, -1 do
        local job = SOUND_RESTART[i]
        job.t = job.t - (tonumber(dt) or 0)
        if job.t <= 0 then
            table.remove(SOUND_RESTART, i)
            if motorReallyRunning(job.ac) then quietCall(job.ac, true) end
        end
    end
end
-- Depuis le hotfix du 22/12/2026, le mod ne note plus rien dans le composant audio du jeu :
-- ses repères sont rangés à part (MARK) et les champs du jeu sont lus par getProp().
local MARK = setmetatable({}, { __mode = "k" })
local function markOf(o)
    local m = MARK[o]
    if not m then m = {}; MARK[o] = m end
    return m
end
-- ac = composant VehicleAudioComponent d'une machine (instance), fam = famille de la machine
local function applySound(ac, fam)
    if ac == nil then return end
    -- Tout à 100 % sur une machine jamais modifiée : rien à faire (pas de relance du son).
    local changed = SOUND.boost ~= 1
    for _, k in ipairs({ "idle", "idleHigh", "load", "run", "tracks" }) do
        if gainOf(k, fam) ~= 1 then changed = true end
    end
    if not changed and not (MARK[ac] and MARK[ac].touched) then return end
    markOf(ac).touched = true
    scaleLayers(getProp(ac, "motorSoundIdle"), gainOf("idle", fam), gainOf("idleHigh", fam))
    scaleLayers(getProp(ac, "motorSoundLoad"), gainOf("load", fam))
    scaleLayers(getProp(ac, "motorSoundRun"), gainOf("run", fam))
    local surface = getProp(ac, "surfaceSound")
    scaleLayers(surface ~= nil and getProp(surface, "layers"), gainOf("tracks", fam))
    local fn, ids, okIds = volumeFn(), {}, 0
    for _, group in ipairs({ "motorSoundIdle", "motorSoundLoad", "motorSoundRun" }) do
        local layers = getProp(ac, group)
        if type(layers) == "table" then
            for _, layer in ipairs(layers) do
                local id = type(layer) == "table" and layer.audioComponentId
                if id ~= nil and not ids[id] then
                    ids[id] = true
                    if fn and pcall(fn, id, SOUND.boost) then okIds = okIds + 1 end
                end
            end
        end
    end
    -- moteur en marche et son jamais relancé depuis le réglage : on le relance une fois
    if fn and okIds > 0 and getProp(ac, "isMotorOn") then
        local pending = {}
        local any = false
        for id in pairs(ids) do if not SOUND_LIVE[id] then pending[id] = true; any = true end end
        if any then restartEngineSound(ac, pending) end
    end
end

-- 1) à la création de chaque machine, quand on y monte (y compris avec Tab), et quand le
--    jeu active ou coupe ses sons (suivi des relances)
if VehicleAudioComponent and type(VehicleAudioComponent.onBodyCreated) == "function" then
    for _, fnName in ipairs({ "onBodyCreated", "onEnter", "_setAudioComponentsActive" }) do
        local orig = VehicleAudioComponent[fnName]
        if type(orig) == "function" then
            VehicleAudioComponent[fnName] = function(self, ...)
                local r = packResults(orig(self, ...))
                if fnName == "_setAudioComponentsActive" then
                    local isActive = ...
                    pcall(function()
                        for _, id in pairs(getProp(self, "audioComponentIds") or {}) do
                            if isActive then
                                if SOUND_OFF[id] then SOUND_LIVE[id] = true end   -- relancé par le jeu après coupure
                            else
                                SOUND_OFF[id], SOUND_LIVE[id] = true, nil
                            end
                        end
                    end)
                end
                pcall(function()
                    local fam = soundFamily(self.vehicle)
                    if fam then applySound(self, fam) end
                end)
                return unpackResults(r, 1, r.n)
            end
        end
    end
else
    log("son des Prinoth : réglage indisponible dans cette version du jeu")
end

-- Bip de recul : le jeu crée un son à part à chaque passage en marche arrière ; on monte
-- son volume et on le relance aussitôt (le volume ne s'applique qu'au démarrage d'un son).
if VehicleAudioComponent and type(VehicleAudioComponent._updateReverseBeep) == "function" then
    local origBeep = VehicleAudioComponent._updateReverseBeep
    local beepErr = false
    VehicleAudioComponent._updateReverseBeep = function(self, ...)
        local before = getProp(self, "reverseBeepComponent")
        local r = packResults(origBeep(self, ...))
        local after = getProp(self, "reverseBeepComponent")
        if after ~= nil and after ~= before then
            pcall(function()
                local fam = soundFamily(self.vehicle)
                if not fam or gainOf("beep", fam) == 1 then return end
                local okV = pcall(AudioComponent.setVolumeMultiplier, after, gainOf("beep", fam))
                local okP = pcall(AudioComponent.play, after)
                if not (okV and okP) and not beepErr then
                    beepErr = true
                    log("ERREUR volume du bip de recul")
                end
            end)
        end
        return unpackResults(r, 1, r.n)
    end
end

-- Klaxon : son à part, gardé par la machine et relancé à chaque appui.
-- On règle son volume juste avant que le jeu le lance : il s'applique dès ce démarrage.
if VehicleAudioComponent and type(VehicleAudioComponent.onHonkPressed) == "function" then
    local origHonk = VehicleAudioComponent.onHonkPressed
    local hornErr = false
    VehicleAudioComponent.onHonkPressed = function(self, ...)
        local id = getProp(self, "honkAudioComponent")
        if id ~= nil then
            pcall(function()
                local fam = soundFamily(self.vehicle)
                if not fam then return end
                local ok = pcall(AudioComponent.setVolumeMultiplier, id, gainOf("horn", fam))
                if not ok and not hornErr then
                    hornErr = true
                    log("ERREUR volume du klaxon")
                end
            end)
        end
        return origHonk(self, ...)
    end
end

-- Bip de marche avant (commande « sirène » du jeu) : créé à chaque appui comme le bip de
-- recul ; on monte son volume et on le relance aussitôt.
if VehicleAudioComponent and type(VehicleAudioComponent.onSirenStart) == "function" then
    local origSiren = VehicleAudioComponent.onSirenStart
    local sirenErr = false
    VehicleAudioComponent.onSirenStart = function(self, ...)
        local before = getProp(self, "sirenComponent")
        local r = packResults(origSiren(self, ...))
        local after = getProp(self, "sirenComponent")
        if after ~= nil and after ~= before then
            pcall(function()
                local fam = soundFamily(self.vehicle)
                if not fam or gainOf("beepFwd", fam) == 1 then return end
                local okV = pcall(AudioComponent.setVolumeMultiplier, after, gainOf("beepFwd", fam))
                local okP = pcall(AudioComponent.play, after)
                if not (okV and okP) and not sirenErr then
                    sirenErr = true
                    log("ERREUR volume du bip de marche avant")
                end
            end)
        end
        return unpackResults(r, 1, r.n)
    end
end

-- 2) deux fois par seconde sur la machine conduite : réglage + relance si besoin
local soundT = 0
local pollSliders   -- défini avec les curseurs, plus bas
local function trackSound(dt)
    if #SOUND_RESTART > 0 then stepEngineRestarts(dt) end
    soundT = soundT + (tonumber(dt) or 0)
    if soundT < 0.5 then return end
    soundT = 0
    if pollSliders then pcall(pollSliders) end
    local root = localVehicle()
    if not valid(root) then return end
    local fam = soundFamily(root)
    if not fam or not VehicleAudioComponent then return end
    local ac = root:getComponentOfType(VehicleAudioComponent)
    if ac then applySound(ac, fam) end
end
P.trackSound = trackSound

-- ---------- Curseurs dans Paramètres > Audio ----------
-- Le jeu laisse ajouter des réglages (g_settingsManager:addSlider), enregistrés dans
-- settings.lua avec les siens. On les place dans le groupe des volumes du jeu.
local SLIDERS = {
    { name = "pecSoundEngine", fam = "prinoth", key = "engine", title = "sndEngine", desc = "sndEngineDesc" },
    { name = "pecSoundTracks", fam = "prinoth", key = "tracks", title = "sndTracks", desc = "sndTracksDesc" },
    { name = "pecSoundSignals", fam = "prinoth", key = "signals", title = "sndSignals", desc = "sndSignalsDesc" },
    { name = "pecSoundEnginePB", fam = "pb", key = "engine", title = "sndEnginePB", desc = "sndEnginePBDesc" },
    { name = "pecSoundTracksPB", fam = "pb", key = "tracks", title = "sndTracksPB", desc = "sndTracksPBDesc" },
    { name = "pecSoundSignalsPB", fam = "pb", key = "signals", title = "sndSignalsPB", desc = "sndSignalsPBDesc" },
}
local SLIDER_BY_NAME = {}
for _, s in ipairs(SLIDERS) do SLIDER_BY_NAME[s.name] = s end

local function setVolume(fam, key, percent)
    local v = (tonumber(percent) or 100) / 100
    if VOL[fam][key] == v then return end
    VOL[fam][key] = v
    -- nouveaux volumes : chaque machine sera relancée (une fois) quand on la conduit
    for id in pairs(SOUND_LIVE) do SOUND_LIVE[id] = nil end
    soundT = 1
end

local slidersDone, captionsDone = false, false
-- Relit la position des curseurs : le jeu ne prévient pas toujours le mod d'un changement.
pollSliders = function()
    local sm = g_settingsManager
    if not (slidersDone and sm and sm.allSettings) then return end
    for _, s in ipairs(SLIDERS) do
        local setting = sm.allSettings[s.name]
        local v = setting and tonumber(setting.currentValue)
        if v then setVolume(s.fam, s.key, v) end
    end
end
local function registerSliders(smArg)
    if slidersDone then return true end
    local sm = smArg or g_settingsManager
    if not sm or type(sm.addSlider) ~= "function" or not sm.allSettings then return false end
    for _, s in ipairs(SLIDERS) do
        if not sm.allSettings[s.name] then
            pcall(sm.addSlider, sm, "audio", s.name, {
                type = "slider", group = "Soundtracks", min = 0, max = 600, stepSize = 10,
                format = "%d %%", default = SOUND_DEFAULT[s.fam][s.key],
                set = function(value) setVolume(s.fam, s.key, value) end,
            })
        end
        local setting = sm.allSettings[s.name]
        if setting then
            if setting.currentValue == nil then setting.currentValue = setting.default or SOUND_DEFAULT[s.fam][s.key] end
            setVolume(s.fam, s.key, setting.currentValue)
        end
    end
    slidersDone = true
    return true
end

-- Titres des curseurs et des touches : le menu cherche des textes du jeu
-- ($ui_Settings_<catégorie>_<nom>_title) ; pour les nôtres, on donne directement le texte traduit.
local KEY_BY_NAME = {}
for _, k in ipairs(KEYS) do KEY_BY_NAME[k.name] = k end
local function hookCaptions()
    if captionsDone then return true end
    local W = WRS_Settings
    if type(W) ~= "table" or type(W._getSettingCaption) ~= "function" then return false end
    local orig = W._getSettingCaption
    W._getSettingCaption = function(self, categoryName, settingName, ...)
        local s = SLIDER_BY_NAME[settingName]
        if s then return tr(s.title), tr(s.desc) end
        local k = KEY_BY_NAME[settingName]
        if k then return tr(k.label) .. tr("modTag"), "" end
        return orig(self, categoryName, settingName, ...)
    end
    captionsDone = true
    return true
end

local function trySettings()
    if not slidersDone then pcall(registerSliders) end
    if not captionsDone then pcall(hookCaptions) end
    return slidersDone and captionsDone
end
pcall(trySettings)
P.trySettings = trySettings
-- Le jeu lit settings.lua après le chargement des mods : on s'inscrit juste avant cette
-- lecture, pour que nos curseurs reprennent leurs valeurs enregistrées.
if SettingsManager and type(SettingsManager.loadFromDisk) == "function" then
    local origLoadDisk = SettingsManager.loadFromDisk
    SettingsManager.loadFromDisk = function(self, ...)
        pcall(registerSliders, self)
        pcall(hookCaptions)
        return origLoadDisk(self, ...)
    end
end
-- Le menu des paramètres est construit à son ouverture : dernier filet si rien n'a marché avant.
if WRS_Settings and type(WRS_Settings.buildSettingsList) == "function" then
    local origBuild = WRS_Settings.buildSettingsList
    WRS_Settings.buildSettingsList = function(self, ...)
        pcall(trySettings)
        return origBuild(self, ...)
    end
end
log("Chargé v" .. T.version)
