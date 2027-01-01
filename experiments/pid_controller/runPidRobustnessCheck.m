function runPidRobustnessCheck()
%RUNPIDROBUSTNESSCHECK PID controller away from its design conditions.
%   Part 1 changes the wind by 2 m/s across the whole above-rated range. Part 2
%   uses faster and slower pitch actuators, because their response time is an
%   assumption (A-15). Part 3 changes the time between controller updates.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

turbine = getTurbineParameters();
actuator = getPitchActuatorParameters();
controller = createPidController();

fprintf("\nPID, sudden wind change of 2 m/s, deviation from rated speed\n");
fprintf("  %-14s %9s %9s %12s %12s\n", "Wind (m/s)", "Highest", "Lowest", "Within 1 %", "End (rpm)");
for lowerSpeed = [12 14 16 18 20 23]
    for change = [lowerSpeed, lowerSpeed + 2; lowerSpeed + 2, lowerSpeed].'
        wind = createWindProfile("step", change.', StartTime=2);
        results = simulateClosedLoop(turbine, actuator, controller, wind, 60);
        deviation = (results.rotorSpeed ./ results.referenceRotorSpeed - 1) * 100;
        fprintf("  %2d -> %2d       %7.2f %% %7.2f %% %10.1f s %12.4f\n", change, max(deviation), ...
            min(deviation), findSettlingTime(results) - 2, results.rotorSpeedRpm(end));
    end
end

fprintf("\nPID with other pitch actuators, rotor starts 2 %% too fast\n");
fprintf("  %-8s %-15s %12s %26s %10s\n", "Wind", "Response time", "Lowest", "Swing, 30 to 40 s", "Damping");
for windSpeed = [13 25]
    wind = createWindProfile("constant", windSpeed);
    for timeConstant = [0.2 0.3 0.45 1.2]
        changedActuator = actuator;
        changedActuator.timeConstant = timeConstant;
        results = simulateClosedLoop(turbine, changedActuator, controller, wind, 40, ...
            InitialRotorSpeed=1.02 * turbine.ratedRotorSpeed);
        lastPart = results.rotorSpeedRpm(results.time >= 30);
        fprintf("  %2d m/s   %.2f s       %12.3f rpm %18.4f rpm %10.2f\n", windSpeed, timeConstant, ...
            min(results.rotorSpeedRpm), max(lastPart) - min(lastPart), ...
            calculateLoopDamping(linearizeTurbine(turbine, windSpeed), pidConfig(), changedActuator));
    end
end

fprintf("\nPID with other time steps, wind step from 14 to 16 m/s\n");
fprintf("  %-12s %12s %12s %30s\n", "Time step", "Highest", "Lowest", "Largest change against 0.0125 s");
wind = createWindProfile("step", [14 16], StartTime=10);
reference = simulateClosedLoop(turbine, actuator, controller, wind, 50);
for timeStep = [0.00625 0.0125 0.025 0.05 0.1]
    results = simulateClosedLoop(turbine, actuator, controller, wind, 50, TimeStep=timeStep);
    sameTimes = interp1(reference.time, reference.rotorSpeedRpm, results.time);
    fprintf("  %-7g s    %8.4f rpm %8.4f rpm %26.4f rpm\n", timeStep, max(results.rotorSpeedRpm), ...
        min(results.rotorSpeedRpm), max(abs(results.rotorSpeedRpm - sameTimes)));
end
end
