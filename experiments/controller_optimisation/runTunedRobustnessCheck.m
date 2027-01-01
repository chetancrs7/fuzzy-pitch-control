% Do the tuned controllers keep enough reserve for conditions beyond the tuning?
%
% Compares original and tuned settings in situations that no case of
% optimisationConfig contains:
%   1. An actuator that reacts half as fast as assumed (0.6 s instead of 0.3 s),
%      after a wind step of 2 m/s at both ends of the wind range.
%   2. Very large and sudden wind drops.
%   3. The sensor filter without any noise. It only adds a delay. A controller
%      that reacts too strongly then swings forever.
% For the fuzzy controller, "scaling only" shows the result of the first search.
%
% FinalSwing is the range of the rotor speed in the last 30 s. "Stopped" means that
% the rotor left the range of the turbine model.
%
% Output: results/tables/optimisation_robustness.csv. About three minutes.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

situations = table( ...
    [ 12;  12;  23;  23;  25;  25;  25;  25;  14;  18;  22], ...        % m/s
    [ 14;  14;  25;  25;  18;  14;  13;  12;  14;  18;  22], ...        % m/s
    [0.3; 0.6; 0.3; 0.6; 0.3; 0.3; 0.3; 0.3; 0.3; 0.3; 0.3], ...        % s
    [false(8, 1); true(3, 1)], ...
    'VariableNames', ["WindBefore", "WindAfter", "ActuatorLag", "HasSensorFilter"]);

scalingOnly = fuzzyConfig();
scalingOnly.scaling = tunedFuzzyConfig().scaling;
controllers = struct("type", {"pid", "pid", "fuzzy", "fuzzy", "fuzzy"}, ...
    "settings", {"original", "tuned", "original", "scaling only", "tuned"}, ...
    "config", {pidConfig(), tunedPidConfig(), fuzzyConfig(), scalingOnly, tunedFuzzyConfig()});

robustness = table();
for controller = controllers
    for index = 1:height(situations)
        outcome = simulateSituation(controller, situations(index, :));
        label = table(controller.type, controller.settings, 'VariableNames', ["Controller", "Settings"]);
        robustness = [robustness; label, situations(index, :), outcome]; %#ok<AGROW>
    end
end
projectRoot = fileparts(fileparts(fileparts(which("getTurbineParameters"))));
writetable(robustness, fullfile(projectRoot, "results", "tables", "optimisation_robustness.csv"));
disp(robustness);

function row = simulateSituation(controller, situation)
%SIMULATESITUATION One run of 90 s, described by its extremes and its end.
actuator = actuatorConfig();
actuator.assumed.timeConstant = situation.ActuatorLag;
scenario = simulationConfig().scenarios(1);
scenario.name = "robustness_check";
scenario.title = "Robustness check";
scenario.duration = 90;
if situation.HasSensorFilter
    scenario.windSpeeds = situation.WindBefore;
    scenario.initialSpeedRatio = 1.01; % a small start error shows whether swings die out
    scenario.sensor.filter.isEnabled = true;
    startTime = 0;
else
    scenario.windType = "step";
    scenario.windSpeeds = [situation.WindBefore situation.WindAfter];
    scenario.startTime = 5;
    scenario.initialSpeedRatio = 1;
    startTime = scenario.startTime;
end

% A rotor that stops is a result here and not a problem of the script.
warningState = warning;
restoreWarning = onCleanup(@() warning(warningState));
warning("off", "fuzzyPitch:simulateClosedLoop:leftTable");
warning("off", "fuzzyPitch:calculatePerformanceMetrics:incompleteSimulation");
results = simulateExperiment(createExperiment(scenario, controller.type, ...
    ControllerConfig=controller.config, ActuatorConfig=actuator));
metrics = calculatePerformanceMetrics(results, getTurbineParameters(), ...
    getPitchActuatorParameters(), StartTime=startTime);
isAtEnd = results.time >= scenario.duration - 30;
settlingTime = metrics.settlingTime;
if results.time(end) < scenario.duration - 1
    outcome = "Stopped";
    settlingTime = NaN;
    finalSwing = NaN;
else
    outcome = "Settled";
    if ~metrics.hasSettled
        outcome = "Not settled";
    end
    finalSwing = max(results.rotorSpeedRpm(isAtEnd)) - min(results.rotorSpeedRpm(isAtEnd));
end
row = table(outcome, min(results.rotorSpeedRpm), max(results.rotorSpeedRpm), settlingTime, ...
    finalSwing, 'VariableNames', ["Outcome", "LowestRpm", "HighestRpm", "SettlingTime", "FinalSwing"]);
end
