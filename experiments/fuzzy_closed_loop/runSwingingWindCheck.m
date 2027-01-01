function runSwingingWindCheck()
%RUNSWINGINGWINDCHECK Average rotor speed while the wind swings evenly.
%   The rules react more strongly to a fast rotor than to a slow one. This
%   checks the assumption P-05, that the rotor therefore turns slightly below
%   rated speed on average. The wind is a regular wave and not turbulence.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

turbine = getTurbineParameters();
actuator = getPitchActuatorParameters();
controller = createFuzzyController();

period = 16;                 % s
duration = 4 * period;       % s
time = 0:0.1:duration;

fprintf("\nWind that swings evenly around 18 m/s with a period of %d s\n", period);
for amplitude = [0.5 1 2]    % m/s
    wind = createInputProfile(time, 18 + amplitude * sin(2 * pi * time / period));
    results = simulateClosedLoop(turbine, actuator, controller, wind, duration);

    % Leave out the first period, in which the regular motion develops. The
    % last sample would count the start of a period twice.
    isCounted = results.time >= period & results.time < duration;
    speed = results.rotorSpeedRpm(isCounted);
    reference = results.referenceRotorSpeedRpm(1);
    fprintf("  +/-%.1f m/s: %.3f to %.3f rpm, average %.4f rpm (%+.3f %%), average power %.4f MW\n", ...
        amplitude, min(speed), max(speed), mean(speed), (mean(speed) / reference - 1) * 100, ...
        mean(results.electricalPower(isCounted)) * 1e-6);
end
end
