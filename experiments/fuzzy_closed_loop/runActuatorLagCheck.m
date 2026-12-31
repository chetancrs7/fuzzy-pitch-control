function runActuatorLagCheck()
%RUNACTUATORLAGCHECK Closed loop with faster and slower pitch actuators.
%   The response time of 0.3 s is an assumption (A-15), and other sources lead
%   to values between 0.20 and 0.45 s. The value of 1.2 s is far outside this
%   range. It shows what happens when the blades react too late.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

turbine = getTurbineParameters();
actuator = getPitchActuatorParameters();
controller = createFuzzyController();

fprintf("\nResponse time of the pitch actuator, rotor starts 2 %% too fast\n");
fprintf("  %-8s %-15s %12s %26s\n", "Wind", "Response time", "Lowest", "Swing in the last 10 s");
for windSpeed = [13 25]
    wind = createWindProfile("constant", windSpeed);
    for timeConstant = [0.2 0.3 0.45 1.2]
        actuator.timeConstant = timeConstant;
        results = simulateClosedLoop(turbine, actuator, controller, wind, 40, ...
            InitialRotorSpeed=1.02 * turbine.ratedRotorSpeed);
        lastPart = results.rotorSpeedRpm(results.time >= 30);
        fprintf("  %2d m/s   %.2f s       %12.3f rpm %18.4f rpm\n", windSpeed, timeConstant, ...
            min(results.rotorSpeedRpm), max(lastPart) - min(lastPart));
    end
end
end
