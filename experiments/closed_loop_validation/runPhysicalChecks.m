function runPhysicalChecks()
%RUNPHYSICALCHECKS Does the simulated turbine behave plausibly?
%   Four separate questions:
%     1. Does every run obey its physical laws, and does the controller push in
%        the right direction?
%     2. How much power does one degree of pitch remove? It is not a constant.
%     3. When does closing the blades have the opposite effect?
%     4. What happens without a controller?

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

checkScenarios();
showPitchEffect();
showReversedEffect();
simulateWithoutController();
end

function checkScenarios()
%CHECKSCENARIOS Consistency, direction of the command and pitch effect per run.
%   The direction is wrong when the rotor is more than 1 % too fast and still
%   speeds up, but the command does not turn the blades towards feather. The
%   same applies to a rotor that is too slow and slows down.
turbine = getTurbineParameters();
actuator = getPitchActuatorParameters();
fprintf("\n1. Physical consistency of every scenario\n");
fprintf("  %-22s %-6s %8s %14s %16s %24s\n", "Scenario", "Type", "Checks", ...
    "Energy error", "Wrong direction", "Effect of 1 deg pitch");
for name = [simulationConfig().scenarios.name]
    for type = ["fuzzy", "pid"]
        results = simulateExperiment(createExperiment(name, type));
        checks = checkPhysicalConsistency(results, turbine, actuator);

        margin = 0.01 * results.referenceRotorSpeed;
        isRunningAway = results.speedError > margin & results.angularAcceleration > 0;
        isStalling = results.speedError < -margin & results.angularAcceleration < 0;
        isWrong = isRunningAway & results.pitchRateCommandDeg <= 0 | ...
            isStalling & results.pitchRateCommandDeg >= 0;

        effect = calculatePitchEffect(turbine, results.windSpeed(1:40:end), ...
            results.rotorSpeed(1:40:end), results.pitchAngle(1:40:end));
        fprintf("  %-22s %-6s %4d of %d %12.3f %% %8d samples %8.2f to %5.2f MW/deg\n", ...
            name, type, nnz(checks.IsPassed), height(checks), checks.Value(1), ...
            nnz(isWrong), min(effect), max(effect));
    end
end
end

function showPitchEffect()
%SHOWPITCHEFFECT Power that each further degree removes at rated rotor speed.
turbine = getTurbineParameters();
fprintf("\n2. Change of the aerodynamic power (MW) by each further degree of pitch\n");
fprintf("  %-8s %-13s %9s %9s %9s %9s %9s\n", "Wind", "Steady pitch", ...
    "1st deg", "2nd deg", "3rd deg", "4th deg", "5th deg");
for windSpeed = [12 14 16 18 20 22 25]
    steadyAngle = findSteadyPitchAngle(turbine, windSpeed);
    angles = steadyAngle + deg2rad(0:5);
    power = calculateAerodynamics(turbine, windSpeed, turbine.ratedRotorSpeed, angles).power;
    fprintf("  %2d m/s %9.2f deg  ", windSpeed, rad2deg(steadyAngle));
    fprintf("%10.2f", diff(power) * 1e-6);
    fprintf("\n");
end
end

function showReversedEffect()
%SHOWREVERSEDEFFECT Slow rotors, for which more pitch first adds torque.
%   The flow separates from the blades of a slow rotor. Turning them towards
%   feather attaches it again.
turbine = getTurbineParameters();
angles = 0:1:8;
fprintf("\n3. Aerodynamic torque (MNm) at 12 m/s\n");
fprintf("  %-9s", "Pitch");
fprintf("%6d deg", angles);
fprintf("\n");
for rotorSpeedRpm = [12.1 10 9 8]
    aerodynamics = calculateAerodynamics(turbine, 12, rotorSpeedRpm * pi / 30, deg2rad(angles));
    fprintf("  %4.1f rpm ", rotorSpeedRpm);
    fprintf("%10.2f", aerodynamics.torque * 1e-6);
    fprintf("\n");
end
fprintf("  Needed to hold the speed: %.2f MNm\n", turbine.generatorTorque * 1e-6);
end

function simulateWithoutController()
%SIMULATEWITHOUTCONTROLLER The same wind step with blades that never move.
experiment = createExperiment("wind_step");
idle = struct("name", "idle", "initialState", struct("unused", NaN), ...
    "update", @(state, ~, ~, ~) deal(state, 0));
wind = createWindProfile(experiment.wind.type, experiment.wind.windSpeeds, ...
    StartTime=experiment.wind.startTime);
results = simulateClosedLoop(getTurbineParameters(), getPitchActuatorParameters(), idle, wind, ...
    experiment.duration);
fprintf("\n4. Wind step from 14 to 16 m/s at 10 s without a controller\n  Rotor speed:");
moments = [10 15 20 30 50];
fprintf(" %.2f rpm at %d s,", [interp1(results.time, results.rotorSpeedRpm, moments); moments]);
fprintf(" still rising by %.3f rpm/s\n", results.angularAcceleration(end) * 60 / (2 * pi));
end

function effect = calculatePitchEffect(turbine, windSpeed, rotorSpeed, pitchAngle)
%CALCULATEPITCHEFFECT Change of aerodynamic power for one degree (MW/deg).
change = deg2rad(0.1);
higher = calculateAerodynamics(turbine, windSpeed, rotorSpeed, pitchAngle + change);
lower = calculateAerodynamics(turbine, windSpeed, rotorSpeed, pitchAngle - change);
effect = (higher.power - lower.power) / rad2deg(2 * change) * 1e-6;
end
