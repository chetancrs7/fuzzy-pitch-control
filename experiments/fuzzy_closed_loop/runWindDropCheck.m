function runWindDropCheck()
%RUNWINDDROPCHECK When does a sudden loss of wind stop the rotor?
%   Simulates large wind drops. For a drop that the controller cannot handle,
%   it shows how the blades pass the angle that would give the most torque, and
%   compares this with blades that stop at the balance angle.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

turbine = getTurbineParameters();
actuator = getPitchActuatorParameters();
controller = createFuzzyController();

stepTime = 2; % s

% The stopped simulation is the subject of this check, not a surprise.
previousState = warning("off", "fuzzyPitch:simulateClosedLoop:leftTable");
restoreWarning = onCleanup(@() warning(previousState));

fprintf("\nLarge sudden wind drops\n");
for windSpeeds = [20 13; 25 16; 25 14].'
    wind = createWindProfile("step", windSpeeds.', StartTime=stepTime);
    results = simulateClosedLoop(turbine, actuator, controller, wind, 30);
    fprintf("  %d -> %d m/s: lowest %.2f rpm, within 1 %% after %.1f s\n", windSpeeds, ...
        min(results.rotorSpeedRpm), findSettlingTime(results) - stepTime);
end

windSpeeds = [25 12];
wind = createWindProfile("step", windSpeeds, StartTime=stepTime);
stalled = simulateClosedLoop(turbine, actuator, controller, wind, 40);
fprintf("  %d -> %d m/s: stopped %.1f s after the drop, %s\n", windSpeeds, ...
    stalled.time(end) - stepTime, stalled.stopReason);

fprintf("\n  %-16s %11s %12s %14s %22s\n", "After the drop", "Rotor speed", "Pitch angle", ...
    "Wind torque", "Most torque possible");
for time = stepTime + [2 6 7 8 12 16]
    index = find(stalled.time >= time, 1);
    [bestTorque, bestAngle] = findHighestTorque( ...
        turbine, stalled.windSpeed(index), stalled.rotorSpeed(index));
    fprintf("  %4d s %17.2f rpm %8.2f deg %12.0f %% %10.0f %% at %.1f deg\n", time - stepTime, ...
        stalled.rotorSpeedRpm(index), stalled.pitchAngleDeg(index), ...
        100 * stalled.aerodynamicTorque(index) / turbine.generatorTorque, ...
        100 * bestTorque / turbine.generatorTorque, rad2deg(bestAngle));
end
fprintf("  (torque as a share of the generator torque, 100 %% keeps the speed)\n");

% The same opening speed, but the blades stop where the torques balance.
firstAngle = findSteadyPitchAngle(turbine, windSpeeds(1));
lastAngle = findSteadyPitchAngle(turbine, windSpeeds(2));
openingTime = (firstAngle - lastAngle) / deg2rad(-min(stalled.pitchRateDeg));
prescribedPitch = createInputProfile(stepTime + [0 openingTime], [firstAngle lastAngle]);
prescribed = simulateTurbine(turbine, wind, prescribedPitch, 40);
fprintf("  Blades that open equally fast but stop at %.2f deg: lowest %.2f rpm, " + ...
    "%.2f rpm at the end\n", rad2deg(lastAngle), min(prescribed.rotorSpeedRpm), ...
    prescribed.rotorSpeedRpm(end));
end

function [highestTorque, pitchAngle] = findHighestTorque(turbine, windSpeed, rotorSpeed)
%FINDHIGHESTTORQUE Pitch angle that gives the most torque at one moment.
pitchAngles = linspace(turbine.minPitchAngle, turbine.rotorPerformance.maxPitchAngle, 301);
torques = calculateAerodynamics(turbine, windSpeed, rotorSpeed, pitchAngles).torque;
[highestTorque, index] = max(torques);
pitchAngle = pitchAngles(index);
end
