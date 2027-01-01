function runNumericalChecks()
%RUNNUMERICALCHECKS Can the calculated motion be trusted?
%   Three separate questions:
%     1. How fast does the error shrink with the time step, also when the wind
%        changes between two controller updates?
%     2. Does a different solver find the same motion in every scenario?
%     3. How long may the time step become before the loop turns unstable?
%   runTimeStepCheck in experiments/fuzzy_closed_loop answers how much the
%   standard time step of 0.0125 s influences the result.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

checkConvergence();
compareWithOde45();
checkLongTimeSteps();
end

function checkConvergence()
%CHECKCONVERGENCE Error of the midpoint method for a fixed plan of commands.
%   A controller would react differently with other time steps. The plan changes
%   every 0.2 s, which is a multiple of every tested time step, so only the
%   numerical error remains.
controller = struct("name", "planned", "initialState", struct("unused", NaN), ...
    "update", @(state, ~, ~, time) deal(state, 0.5 * sin(0.7 * 0.2 * floor(time / 0.2 + 1e-9))));
winds = {"Ramp from 13 to 20 m/s", createWindProfile("ramp", [13 20], StartTime=2, RampDuration=6)
    "Step at an update (4 s)", createWindProfile("step", [14 16], StartTime=4)
    "Step between updates (4.0333 s)", createWindProfile("step", [14 16], StartTime=4.0333)};
timeSteps = [0.2 0.1 0.05 0.025 0.0125];
simulate = @(wind, timeStep) simulateClosedLoop(getTurbineParameters(), ...
    getPitchActuatorParameters(), controller, wind, 10, TimeStep=timeStep);

fprintf("\n1. Largest error of the rotor speed (rpm) for a fixed plan of commands\n");
fprintf("  %-34s", "Time step");
fprintf("%10g s", timeSteps);
fprintf("\n");
for row = 1:size(winds, 1)
    precise = simulate(winds{row, 2}, 0.2 / 2048);
    fprintf("  %-34s", winds{row, 1});
    for timeStep = timeSteps
        results = simulate(winds{row, 2}, timeStep);
        preciseSpeed = interp1(precise.time, precise.rotorSpeedRpm, results.time);
        fprintf("%12.1e", max(abs(results.rotorSpeedRpm - preciseSpeed)));
    end
    fprintf("\n");
end
fprintf("  Half the time step gives about a quarter of the error.\n");
end

function compareWithOde45()
%COMPAREWITHODE45 Repeat every scenario with the solver of simulateTurbine.
%   It receives the recorded pitch angles and chooses its own time steps.
fprintf("\n2. Largest difference to simulateTurbine, which uses ode45\n");
for name = [simulationConfig().scenarios.name]
    for type = ["fuzzy", "pid"]
        experiment = createExperiment(name, type);
        results = simulateExperiment(experiment);
        wind = createWindProfile(experiment.wind.type, experiment.wind.windSpeeds, ...
            StartTime=experiment.wind.startTime, RampDuration=experiment.wind.rampDuration);
        other = simulateTurbine(getTurbineParameters(experiment.turbineConfig), wind, ...
            createInputProfile(results.time, results.pitchAngle), experiment.duration, ...
            InitialRotorSpeed=experiment.initialRotorSpeed);
        otherSpeed = interp1(other.time, other.rotorSpeedRpm, results.time);
        fprintf("  %-22s %-6s %9.1e rpm\n", name, type, ...
            max(abs(results.rotorSpeedRpm - otherSpeed)));
    end
end
end

function checkLongTimeSteps()
%CHECKLONGTIMESTEPS Enlarge the time step until the rotor keeps swinging.
%   Strong wind is the hardest case, because the blades have their largest
%   effect there.
fprintf("\n3. Wind step from 23 to 25 m/s at 6 s, simulated for 60 s\n");
fprintf("  %-10s %28s %28s\n", "", "fuzzy", "pid");
fprintf("  %-10s %14s %13s %14s %13s\n", "Time step", "highest speed", "swing at end", ...
    "highest speed", "swing at end");
scenario = findScenario("wind_step");
scenario.windSpeeds = [23 25];
scenario.startTime = 6;

warningState = warning("off", "fuzzyPitch:simulateClosedLoop:leftTable");
restoreWarning = onCleanup(@() warning(warningState));
for timeStep = [0.0125 0.05 0.1 0.2 0.3 0.5 0.75 1 1.5]
    fprintf("  %-7g s ", timeStep);
    for type = ["fuzzy", "pid"]
        results = simulateExperiment(createExperiment(scenario, type, Duration=60, TimeStep=timeStep));
        swing = "stopped";
        if results.isComplete
            lastSpeeds = results.rotorSpeedRpm(results.time > 45);
            swing = sprintf("%.3f rpm", max(lastSpeeds) - min(lastSpeeds));
        end
        fprintf("%10.3f rpm %13s ", max(results.rotorSpeedRpm), swing);
    end
    fprintf("\n");
end
end
