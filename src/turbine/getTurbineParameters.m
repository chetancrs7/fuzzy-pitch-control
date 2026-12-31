function turbine = getTurbineParameters(config)
%GETTURBINEPARAMETERS Checked turbine parameters in SI units.
%   TURBINE = GETTURBINEPARAMETERS() uses the values from turbineConfig.
%   TURBINE = GETTURBINEPARAMETERS(CONFIG) uses a changed copy of them, for
%   example to study the effect of a different inertia.
%
%   Rotor quantities belong to the low-speed shaft. TURBINE has these fields:
%     rotorRadius          - Distance from hub centre to blade tip (m).
%     sweptArea            - Area swept by the coned rotor (m^2).
%     airDensity           - (kg/m^3)
%     rotorPerformance     - Power coefficient interpolant and its limits.
%     rotorInertia         - Blades and hub (kg*m^2).
%     drivetrainInertia    - Rotor and reflected generator (kg*m^2).
%     rotorDamping         - Speed-dependent loss (N*m*s/rad).
%     gearboxRatio         - Generator speed divided by rotor speed (-).
%     generatorTorque      - Constant generator torque, reflected (N*m).
%     generatorEfficiency  - Electrical divided by mechanical power (-).
%     ratedRotorSpeed      - (rad/s)
%     ratedMechanicalPower - (W)
%     ratedElectricalPower - (W)
%     ratedWindSpeed       - (m/s)
%     cutOutWindSpeed      - (m/s)
%     minPitchAngle, maxPitchAngle - Pitch settings of the turbine (rad).

arguments
    config (1,1) struct = turbineConfig()
end

checkConfiguration(config);
reference = config.reference;

turbine.rotorRadius = reference.rotorRadius;
turbine.airDensity = reference.airDensity;

% The blades lean forward by the precone angle, so they sweep a slightly
% smaller circle. The power coefficient table is based on this smaller area,
% but on the full radius for the tip-speed ratio.
conedRadius = reference.rotorRadius * cosd(reference.preconeAngleDeg);
turbine.sweptArea = calculateSweptArea(conedRadius);
turbine.rotorPerformance = createRotorPerformance(config.aerodynamics);

turbine.rotorInertia = calculateRotorInertia(reference);
turbine.drivetrainInertia = turbine.rotorInertia + ...
    reference.gearboxRatio^2 * reference.generatorInertia;
turbine.rotorDamping = config.assumed.rotorDamping;

% A gearbox that lowers the speed by N raises the torque by N, so that power
% stays the same on both sides.
turbine.gearboxRatio = reference.gearboxRatio;
turbine.generatorTorque = reference.gearboxRatio * reference.ratedGeneratorTorque;
turbine.generatorEfficiency = reference.generatorEfficiency;

turbine.ratedRotorSpeed = reference.ratedRotorSpeedRpm * 2 * pi / 60;
turbine.ratedMechanicalPower = reference.ratedMechanicalPower;
turbine.ratedElectricalPower = reference.ratedElectricalPower;
turbine.ratedWindSpeed = reference.ratedWindSpeed;
turbine.cutOutWindSpeed = reference.cutOutWindSpeed;
turbine.minPitchAngle = deg2rad(reference.minPitchAngleDeg);
turbine.maxPitchAngle = deg2rad(reference.maxPitchAngleDeg);
end

function rotorInertia = calculateRotorInertia(reference)
%CALCULATEROTORINERTIA Move the blade inertia from its root to the shaft.
%   The report gives blade inertia about the blade root. The root sits one
%   hub radius away from the shaft, which adds two terms. Precone brings the
%   mass closer to the shaft and reduces the result by cos^2.

inertiaPerBlade = reference.bladeSecondMoment + ...
    2 * reference.hubRadius * reference.bladeFirstMoment + ...
    reference.hubRadius^2 * reference.bladeMass;
rotorInertia = reference.bladeCount * inertiaPerBlade * ...
    cosd(reference.preconeAngleDeg)^2 + reference.hubInertia;
end

function rotorPerformance = createRotorPerformance(aerodynamics)
%CREATEROTORPERFORMANCE Build the interpolant, with pitch angle in radians.

performance = readPowerCoefficientTable(aerodynamics.tableFile);
tipSpeedRatio = performance.tipSpeedRatio;
pitchAngle = deg2rad(performance.pitchAngleDeg);

rotorPerformance.interpolant = griddedInterpolant({tipSpeedRatio, pitchAngle}, ...
    performance.powerCoefficient, char(aerodynamics.interpolationMethod), 'nearest');
rotorPerformance.minTipSpeedRatio = min(tipSpeedRatio);
rotorPerformance.maxTipSpeedRatio = max(tipSpeedRatio);
rotorPerformance.minPitchAngle = min(pitchAngle);
rotorPerformance.maxPitchAngle = max(pitchAngle);
end

function checkConfiguration(config)
%CHECKCONFIGURATION Stop with a clear message when a value cannot be used.

mayBeZero = ["minPitchAngleDeg", "preconeAngleDeg", "rotorDamping"];
expected.reference = ["ratedElectricalPower", "ratedMechanicalPower", ...
    "ratedRotorSpeedRpm", "ratedGeneratorSpeedRpm", "ratedGeneratorTorque", ...
    "cutInWindSpeed", "ratedWindSpeed", "cutOutWindSpeed", ...
    "minPitchAngleDeg", "maxPitchAngleDeg", ...
    "rotorRadius", "preconeAngleDeg", "airDensity", ...
    "bladeCount", "hubRadius", "bladeMass", "bladeFirstMoment", ...
    "bladeSecondMoment", "hubInertia", "generatorInertia", ...
    "gearboxRatio", "generatorEfficiency"];
expected.assumed = "rotorDamping";

for group = ["reference", "assumed"]
    for name = expected.(group)
        if ~isfield(config, group) || ~isfield(config.(group), name)
            error("fuzzyPitch:getTurbineParameters:missingParameter", ...
                "The turbine configuration has no value for %s.%s.", group, name);
        end
        value = config.(group).(name);
        isUsable = isnumeric(value) && isreal(value) && isscalar(value) && ...
            isfinite(value) && (value > 0 || (value == 0 && ismember(name, mayBeZero)));
        if ~isUsable
            error("fuzzyPitch:getTurbineParameters:invalidParameter", ...
                "%s.%s must be one finite, positive number.", group, name);
        end
    end
end

reference = config.reference;
if reference.generatorEfficiency > 1
    error("fuzzyPitch:getTurbineParameters:invalidParameter", ...
        "reference.generatorEfficiency must not be more than 1.");
end
if ~issorted([reference.cutInWindSpeed, reference.ratedWindSpeed, ...
        reference.cutOutWindSpeed], "strictascend")
    error("fuzzyPitch:getTurbineParameters:invalidParameter", ...
        "Wind speeds must increase from cut-in to rated to cut-out.");
end
if reference.minPitchAngleDeg >= reference.maxPitchAngleDeg
    error("fuzzyPitch:getTurbineParameters:invalidParameter", ...
        "reference.minPitchAngleDeg must be less than reference.maxPitchAngleDeg.");
end
end
