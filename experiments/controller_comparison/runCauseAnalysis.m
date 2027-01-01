% Why do the controllers differ?
%
% The comparison says what happened. This script tests five explanations. Every one
% makes a prediction that could turn out to be wrong:
%
%   1. Strength    - How strongly does each controller react near the reference? If
%                    this alone decides the speed error in turbulence, a PID controller
%                    with the strength of the tuned fuzzy controller must be as accurate.
%                    Its results with noise show the price of this strength.
%   2. Noise       - The rules react to a rising speed but hardly to a falling one. If
%                    this shifts the rotor speed, the shift can be calculated from the
%                    rules and the noise alone, without any simulation.
%   3. Mirrored rules - With rules that treat both directions equally, this shift must
%                    disappear. Only a copy is changed. The project keeps its rules.
%   4. PID command - Which of its three parts turns noise into blade movement?
%   5. Large wind drop - If the slow return of the blades loses the rotor, every
%                    controller with a faster return must keep it.
%
% It needs the stored results of the cases turbulence_20, noise_weak, noise_strong,
% noise_filtered and drop_25_13, and simulates controllers that are not part of the
% project.
%
% Output: results/tables/comparison_cause_*.csv. About three minutes.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

settings = comparisonConfig();
configurations = settings.configurations;
loadCase = @(name) loadComparison(settings.cases([settings.cases.name] == name), configurations);

% --- 1. Strength of the reaction ---
turbulence = loadCase("turbulence_20");
strength = table();
for configuration = configurations
    gains = estimateGains(turbulence.runs.(configuration.name));
    strength = [strength; describeLoop(configuration.label, gains, configuration.config, ...
        configuration.controllerType, turbulence.trials, configuration.name)]; %#ok<AGROW>
end

% A PID controller that reacts as strongly as the tuned fuzzy controller.
strongPid = pidConfig();
strongPid.gains.proportional = strength.Proportional(3);
strongPid.gains.derivative = strength.Derivative(3);
strongPid.derivativeFilterTime = 0;
noIntegral = strongPid;
noIntegral.gains.integral = 0;
for variant = struct("label", {"PID with this strength", "The same without integral"}, ...
        "config", {strongPid, noIntegral})
    experiment = turbulence.experiments(2);
    experiment.controllerConfig = variant.config;
    metrics = measure(simulateExperiment(experiment));
    row = strength(3, :);
    row.Controller = variant.label;
    row.Integral = variant.config.gains.integral;
    row.LowestDamping = findLowestDamping(variant.config);
    row.SpeedRmse = metrics.speedRmse;
    row.PitchTravelRate = metrics.pitchTravelRate;
    strength = [strength; row]; %#ok<AGROW>
end
strength.Properties.VariableUnits = ["", "deg/s per rad/s", "deg/s per rad", ...
    "deg/s per rad/s²", "-", "-", "% of rated", "°/min"];
fprintf("\n1. Strength of the reaction in turbulence_20, seed 301\n");
disp(strength);
saveResultTable("comparison_cause_strength", strength);

% The price of the strength: the same controllers in other situations.
price = table();
for name = ["turbulence_20", "noise_strong", "noise_filtered"]
    comparison = loadCase(name);
    isFirstSeed = comparison.trials.Seed == 301;
    for configuration = configurations(3:4)
        trial = comparison.trials(isFirstSeed & comparison.trials.Configuration == configuration.name, :);
        price = [price; describePrice(name, configuration.label, trial.SpeedRmse, ...
            trial.PitchTravelRate, trial.LimitRequestShare)]; %#ok<AGROW>
    end
    experiment = comparison.experiments(4);
    experiment.controllerConfig = strongPid;
    metrics = measure(simulateExperiment(experiment));
    price = [price; describePrice(name, "PID with the strength of tuned fuzzy", metrics.speedRmse, ...
        metrics.pitchTravelRate, metrics.limitRequestShare)]; %#ok<AGROW>
end
price.Properties.VariableUnits = ["", "", "% of rated", "°/min", "%"];
fprintf("\n1b. The price of this strength, seed 301\n");
disp(price);
saveResultTable("comparison_cause_price", price);

% --- 2. and 3. Noise and the direction of the rules ---
noise = table();
for name = ["noise_weak", "noise_strong", "noise_filtered"]
    comparison = loadCase(name);
    for configuration = configurations([configurations.controllerType] == "fuzzy")
        isShown = comparison.trials.Configuration == configuration.name;
        mirrored = mirrorRules(configuration.config);
        experiment = comparison.experiments([configurations.name] == configuration.name);
        experiment.controllerConfig = mirrored;
        mirroredMetrics = measure(simulateExperiment(experiment));
        noise = [noise; table(name, configuration.label, ...
            predictShift(configuration.config, comparison.item.scenario.sensor), ...
            mean(comparison.trials.MeanSpeedError(isShown)), ...
            predictShift(mirrored, comparison.item.scenario.sensor), ...
            mirroredMetrics.meanSpeedError, mean(comparison.trials.SpeedRmse(isShown)), ...
            mirroredMetrics.speedRmse, 'VariableNames', ["Case", "Controller", ...
            "Predicted", "Simulated", "PredictedMirrored", "SimulatedMirrored", ...
            "SpeedRmse", "SpeedRmseMirrored"])]; %#ok<AGROW>
    end
end
noise.Properties.VariableUnits = ["", "", repmat("% of rated", 1, 6)];
fprintf("\n2. and 3. Mean speed error that noise causes (%% of rated)\n");
disp(noise);
saveResultTable("comparison_cause_noise", noise);

% --- 4. Parts of the PID command ---
parts = table();
for name = ["turbulence_20", "noise_strong", "noise_filtered"]
    comparison = loadCase(name);
    for configuration = configurations([configurations.controllerType] == "pid")
        controller = comparison.runs.(configuration.name).controller;
        parts = [parts; table(name, configuration.label, rms(controller.proportionalDeg), ...
            rms(controller.integralDeg), rms(controller.derivativeDeg), 'VariableNames', ...
            ["Case", "Controller", "Proportional", "Integral", "Derivative"])]; %#ok<AGROW>
    end
end
parts.Properties.VariableUnits = ["", "", "°/s", "°/s", "°/s"];
fprintf("\n4. Parts of the PID command, root mean square (deg/s), seed 301\n");
disp(parts);
saveResultTable("comparison_cause_pid_parts", parts);

% --- 5. Large wind drop ---
drop = loadCase("drop_25_13");
runs = struct2cell(drop.runs);
labels = [configurations.label];
for index = [1 3]
    experiment = drop.experiments(index);
    experiment.controllerConfig = mirrorRules(configurations(index).config);
    warningState = warning("off", "fuzzyPitch:simulateClosedLoop:leftTable");
    runs{end + 1} = simulateExperiment(experiment); %#ok<SAGROW>
    warning(warningState);
    labels(end + 1) = configurations(index).label + ", mirrored rules"; %#ok<SAGROW>
end
fastestReturn = cellfun(@(run) min(run.pitchRateDeg), runs(:));
lowestSpeed = cellfun(@(run) min(run.rotorSpeedRpm), runs(:));
isKept = cellfun(@(run) run.isComplete, runs(:));
returns = table(labels.', fastestReturn, lowestSpeed, isKept, 'VariableNames', ...
    ["Controller", "FastestReturn", "LowestRotorSpeed", "KeepsTheRotor"]);
returns.Properties.VariableUnits = ["", "°/s", "rpm", ""];
fprintf("\n5. Wind drop from 25 to 13 m/s\n");
disp(returns);
saveResultTable("comparison_cause_drop", returns);

function gains = estimateGains(run)
%ESTIMATEGAINS Linear controller that explains the recorded commands best.
%   Least squares for command = a + Kp * error + Kd * error rate. The share of the
%   movement that it explains says whether this description is allowed.
error = run.filteredRotorSpeed - run.referenceRotorSpeed;
errorRate = [0; diff(error) ./ diff(run.time)];
inputs = [ones(size(error)), error, errorRate];
factors = inputs \ run.controllerOutputDeg;
residual = run.controllerOutputDeg - inputs * factors;
gains.proportional = factors(2);
gains.derivative = factors(3);
gains.explained = 1 - var(residual) / var(run.controllerOutputDeg);
end

function row = describeLoop(label, gains, config, controllerType, trials, name)
%DESCRIBELOOP Estimated strength of one controller, and how it did with seed 301.
integral = 0;
equivalent = pidConfig();
equivalent.gains.proportional = gains.proportional;
equivalent.gains.derivative = gains.derivative;
equivalent.gains.integral = 0;
equivalent.derivativeFilterTime = 0;
if controllerType == "pid"
    equivalent = config; % the real gains are known
    integral = config.gains.integral;
end
trial = trials(trials.Configuration == name & trials.Seed == 301, :);
row = table(label, equivalent.gains.proportional, integral, equivalent.gains.derivative, ...
    gains.explained, findLowestDamping(equivalent), trial.SpeedRmse, trial.PitchTravelRate, ...
    'VariableNames', ["Controller", "Proportional", "Integral", "Derivative", "Explained", ...
    "LowestDamping", "SpeedRmse", "PitchTravelRate"]);
end

function lowest = findLowestDamping(config)
%FINDLOWESTDAMPING Smallest damping ratio of the linear loop from 12 to 25 m/s.
linear = linearizeTurbine(getTurbineParameters(), 12:25);
lowest = min(calculateLoopDamping(linear, config, getPitchActuatorParameters()));
end

function config = mirrorRules(config)
%MIRRORRULES Rules that treat "too slow" exactly like "too fast", only reversed.
config.rules.commands = ["DecreaseFast", "DecreaseFast", "Decrease"; ...
    "Decrease", "Hold", "Increase"; "Increase", "IncreaseFast", "IncreaseFast"];
end

function row = describePrice(name, label, speedRmse, pitchTravelRate, limitRequestShare)
%DESCRIBEPRICE One row of the table about the price of a strong reaction.
row = table(name, label, speedRmse, pitchTravelRate, limitRequestShare, 'VariableNames', ...
    ["Case", "Controller", "SpeedRmse", "PitchTravelRate", "LimitRequestShare"]);
end

function shift = predictShift(config, sensor)
%PREDICTSHIFT Speed error at which the mean command under noise is zero (% of rated).
%   The blades rest on average only where the mean command is zero. Everywhere else,
%   they would keep turning in one direction. The calculation needs the rules and the
%   random errors of the sensor, but neither the turbine nor a simulation.
timeStep = simulationConfig().timeStep;
count = 6000;
errors = sensor.noise.standardDeviation * randn(RandStream("Threefry", "Seed", 1), count + 200, 1);
if sensor.filter.isEnabled
    newShare = 1 - exp(-timeStep / sensor.filter.timeConstant);
    errors = filter(newShare, [1, newShare - 1], errors);
end
errorRates = diff(errors) / timeStep;
errorRates = errorRates(200:end);
errors = errors(201:end);

fis = createPitchFIS(config);
ratedSpeed = getTurbineParameters().ratedRotorSpeed;
findCommand = @(shiftPercent) findMeanCommand(config, fis, ...
    errors + shiftPercent / 100 * ratedSpeed, errorRates);
shift = fzero(findCommand, [-9 9], optimset("TolX", 1e-3));
end

function command = findMeanCommand(config, fis, errors, errorRates)
%FINDMEANCOMMAND Average of the normalised command over many measurements.
[errorNorm, rateNorm] = normalizeFuzzyInputs(config, errors, errorRates);
command = mean(evalfis(fis, [errorNorm, rateNorm]));
end

function metrics = measure(results)
%MEASURE Measures of one simulation with the standard settings.
metrics = calculatePerformanceMetrics(results, getTurbineParameters(), getPitchActuatorParameters());
end
