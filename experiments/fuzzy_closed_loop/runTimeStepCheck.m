function runTimeStepCheck()
%RUNTIMESTEPCHECK How much do the numerical method and time step matter?
%   Three separate questions:
%     1. Is the rotor speed integrated accurately between controller updates?
%        The same commands are replayed through ode45 with tight tolerances.
%     2. Does the result depend on how often the controller runs?
%     3. Is the controller fast enough for its time step?

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

scenario = simulationConfig().scenarios([simulationConfig().scenarios.name] == "wind_step");
controller = createFuzzyController();
turbine = getTurbineParameters();
actuator = getPitchActuatorParameters();
wind = createWindProfile(scenario.windType, scenario.windSpeeds, StartTime=scenario.startTime);
duration = 25; % s, contains the whole reaction to the step at 10 s
simulate = @(timeStep) simulateClosedLoop(turbine, actuator, controller, wind, duration, ...
    TimeStep=timeStep);

reference = simulate(simulationConfig().timeStep);
exactSpeedRpm = integrateWithOde45(turbine, actuator, wind, reference) * 60 / (2 * pi);
fprintf("\nTime step check, wind step from 14 to 16 m/s\n");
fprintf("  Integration error of the midpoint method: at most %.1e rpm\n", ...
    max(abs(reference.rotorSpeedRpm - exactSpeedRpm)));

fprintf("  %-12s %12s %12s %30s\n", "Time step", "Highest", "Lowest", "Largest change against 0.0125 s");
for timeStep = [0.00625 0.0125 0.025 0.05 0.1 0.2]
    results = simulate(timeStep);
    sameTimes = interp1(reference.time, reference.rotorSpeedRpm, results.time);
    fprintf("  %-7g s    %8.4f rpm %8.4f rpm %26.4f rpm\n", timeStep, ...
        max(results.rotorSpeedRpm), min(results.rotorSpeedRpm), ...
        max(abs(results.rotorSpeedRpm - sameTimes)));
end

fprintf("  One controller update takes %.2f ms (median), and the time step is %.1f ms\n", ...
    measureUpdateTime(controller, turbine) * 1000, simulationConfig().timeStep * 1000);
end

function updateTime = measureUpdateTime(controller, turbine)
%MEASUREUPDATETIME Median calculation time of one controller update (s).
state = controller.initialState;
updateTimes = zeros(2000, 1);
for index = 1:numel(updateTimes)
    rotorSpeed = turbine.ratedRotorSpeed * (1 + 0.05 * sin(index / 50));
    timer = tic;
    state = controller.update(state, rotorSpeed, turbine.ratedRotorSpeed, index * 0.0125);
    updateTimes(index) = toc(timer);
end
updateTime = median(updateTimes);
end

function rotorSpeed = integrateWithOde45(turbine, actuator, wind, results)
%INTEGRATEWITHODE45 Rotor speed for the recorded commands, solved precisely.
%   The solver restarts at every controller update, because the command jumps
%   there. The wind of a step profile is constant between two updates.
solverOptions = odeset("RelTol", 1e-10, "AbsTol", 1e-12);
rotorSpeed = results.rotorSpeed;
actuatorState = createPitchActuatorState(actuator, results.pitchAngle(1));
for index = 1:numel(results.time) - 1
    command = results.pitchRateCommandDeg(index);
    timeStep = results.time(index + 1) - results.time(index);
    windSpeed = wind.valueAt(results.time(index));
    [~, solution] = ode45(@(elapsed, speed) accelerationAt(elapsed, speed), ...
        [0 timeStep / 2 timeStep], rotorSpeed(index), solverOptions);
    rotorSpeed(index + 1) = solution(end);
    actuatorState = updatePitchActuator(actuator, actuatorState, command, timeStep);
end

    function acceleration = accelerationAt(elapsed, speed)
        pitchState = actuatorState;
        if elapsed > 0
            pitchState = updatePitchActuator(actuator, actuatorState, command, elapsed);
        end
        aerodynamics = calculateAerodynamics(turbine, windSpeed, speed, pitchState.pitchAngle);
        acceleration = calculateRotorAcceleration(turbine, aerodynamics.torque, ...
            turbine.generatorTorque, speed);
    end
end
