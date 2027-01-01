function config = comparisonConfig()
%COMPARISONCONFIG Everything that decides how the two controllers are compared.
%   CONFIG = COMPARISONCONFIG() returns the configurations, the experiments and the
%   rules for the statistics. runComparison uses it. All values were fixed before
%   the first comparison was simulated.
%
%   Fields:
%     configurations - Structure array with the four compared settings:
%       name, label    - Used in tables and in figures.
%       controllerType - "fuzzy" or "pid".
%       settings       - "original" (the baseline) or "tuned" (the optimised
%                        settings of the parameter search).
%       config         - Structure in the format of fuzzyConfig or pidConfig.
%     pairs          - Structure array with the four comparisons. first and second
%                      are names of configurations.
%     cases          - Structure array with one element per wind situation:
%       experiment     - Name of the experiment to which the case belongs.
%       name, label    - Used in files and tables, and in figures.
%       scenario       - In the format of simulationConfig().scenarios.
%       response       - What kind of disturbance it is. keepMeaningfulMeasures
%                        explains the words and removes measures without a meaning.
%       startTime      - Evaluation begins here, when the disturbance starts (s).
%       disturbanceEnd - Moment at which the wind stops changing (s).
%       seeds          - One simulation for each seed. Empty when nothing is random.
%     measures       - Table with the name, label, unit and group of the measures
%                      that the tables and figures show.
%     statistics     - Confidence level, significance level, the tested measures and
%                      the smallest difference that matters for each of them.
%     tolerance         - Band in which the rotor counts as settled (% of rated).
%     reversalTolerance - Smallest counted movement in the other direction (deg).
%
%   The reasons are in docs/validation/controller_comparison_methodology.md.

config.configurations = [ ...
    describeConfiguration("fuzzy_original", "Fuzzy, original", "fuzzy", "original", fuzzyConfig()), ...
    describeConfiguration("pid_original", "PID, original", "pid", "original", pidConfig()), ...
    describeConfiguration("fuzzy_tuned", "Fuzzy, tuned", "fuzzy", "tuned", tunedFuzzyConfig()), ...
    describeConfiguration("pid_tuned", "PID, tuned", "pid", "tuned", tunedPidConfig())];

config.pairs = struct( ...
    "name", {"A", "B", "C", "D"}, ...
    "title", {"Original fuzzy and original PID", "Tuned fuzzy and tuned PID", ...
    "Original and tuned fuzzy", "Original and tuned PID"}, ...
    "first", {"fuzzy_original", "fuzzy_tuned", "fuzzy_original", "pid_original"}, ...
    "second", {"pid_original", "pid_tuned", "fuzzy_tuned", "pid_tuned"});

config.cases = [describeSteadyWind(), describeWindStep(), describeWindRamp(), ...
    describeWindDecrease(), describeTurbulentWind(), describeSensorNoise(), ...
    describeSensorBias(), describeCombinedDisturbances()];

config.measures = describeMeasures();

% --- Statistics ---
config.statistics.confidenceLevel = 0.95;
config.statistics.significanceLevel = 0.05;
% A difference matters when it is at least a tenth of the size that is ordinary for
% this turbine. The sizes are the scales of optimisationConfig. This is a choice of
% the project and no standard.
scales = optimisationConfig().objective.scales;
config.statistics.testedMeasures = struct( ...
    "name", {"SpeedRmse", "SpeedMae", "MaxSpeedError", "PowerFluctuation", ...
    "PitchTravelRate", "PitchReversalRate"}, ...
    "smallestRelevant", {0.1 * scales.speed, 0.1 * scales.speed, 0.1 * scales.overshoot, ...
    0.1 * scales.power, 0.1 * scales.pitchActivity, 6}); % the last one: every 10 s

config.tolerance = optimisationConfig().objective.tolerance;
% The furthest that the blades can turn within one time step.
actuator = actuatorConfig();
config.reversalTolerance = actuator.reference.maxPitchRateDeg * actuator.simulation.sampleTime;
end

function cases = describeSteadyWind()
%DESCRIBESTEADYWIND A: constant wind at both ends and in the middle of the range.
% In constant wind nothing would happen, so the rotor starts 5 % too fast.
scenario = findScenario("steady_state");
scenario.duration = 60;
speeds = [13 18 24];
for index = numel(speeds):-1:1
    scenario.windSpeeds = speeds(index);
    cases(index) = describeCase("steady_wind", "steady_" + speeds(index), ...
        speeds(index) + " m/s", scenario, "start_error", 0, 0, []);
end
end

function cases = describeWindStep()
%DESCRIBEWINDSTEP B: 2 m/s more wind at once, at three places of the range.
scenario = findScenario("wind_step");
scenario.duration = 70;
speeds = [14 18 22];
for index = numel(speeds):-1:1
    scenario.windSpeeds = speeds(index) + [0 2];
    cases(index) = describeCase("wind_step", ...
        join(["step", speeds(index), speeds(index) + 2], "_"), ...
        speeds(index) + " to " + (speeds(index) + 2) + " m/s at once", scenario, ...
        "step", scenario.startTime, scenario.startTime, []);
end
end

function cases = describeWindRamp()
%DESCRIBEWINDRAMP C: gradually more wind within 40 s.
scenario = findScenario("wind_ramp");
scenario.duration = 90;
lowRamp = scenario;
highRamp = scenario;
highRamp.windSpeeds = [18 24];
rampEnd = scenario.startTime + scenario.rampDuration;
cases = [ ...
    describeCase("wind_ramp", "ramp_13_20", "13 to 20 m/s in 40 s", lowRamp, ...
        "ramp", scenario.startTime, rampEnd, []), ...
    describeCase("wind_ramp", "ramp_18_24", "18 to 24 m/s in 40 s", highRamp, ...
        "ramp", scenario.startTime, rampEnd, [])];
end

function cases = describeWindDecrease()
%DESCRIBEWINDDECREASE D: less wind, gradually, at once, and much less at once.
% The large drop is an extreme case. The parameter search had already shown that the
% tuned fuzzy controller has a weakness there, see fuzzy_optimisation.md.
gradual = findScenario("wind_decrease");
gradual.duration = 90;
sudden = findScenario("wind_step");
sudden.duration = 70;
sudden.windSpeeds = [16 14];
large = sudden;
large.windSpeeds = [25 13];
cases = [ ...
    describeCase("wind_decrease", "decrease_20_13", "20 to 13 m/s in 40 s", gradual, ...
        "ramp", gradual.startTime, gradual.startTime + gradual.rampDuration, []), ...
    describeCase("wind_decrease", "drop_16_14", "16 to 14 m/s at once", sudden, ...
        "step", sudden.startTime, sudden.startTime, []), ...
    describeCase("wind_decrease", "drop_25_13", "25 to 13 m/s at once", large, ...
        "step", large.startTime, large.startTime, [])];
end

function cases = describeTurbulentWind()
%DESCRIBETURBULENTWIND E: ten minutes of turbulence at two mean wind speeds.
% With 10 % turbulence, every seed stays between rated speed (11.4 m/s) and the highest
% operating wind speed of the turbine (25 m/s).
scenario = findScenario("turbulent_wind");
speeds = [17 20];
for index = numel(speeds):-1:1
    scenario.windSpeeds = speeds(index);
    cases(index) = describeCase("turbulent_wind", "turbulence_" + speeds(index), ...
        "Mean " + speeds(index) + " m/s", scenario, "continuous", 0, Inf, comparisonSeeds());
end
end

function cases = describeSensorNoise()
%DESCRIBESENSORNOISE F: strong noise, a tenth of it, and strong noise with a filter.
strong = findScenario("sensor_noise");
weak = strong;
weak.sensor.noise.standardDeviation = 0.1 * strong.sensor.noise.standardDeviation;
filtered = findScenario("sensor_filter");
cases = [ ...
    describeCase("sensor_noise", "noise_weak", "Weak noise (0.02 rpm)", weak, ...
        "continuous", 0, Inf, comparisonSeeds()), ...
    describeCase("sensor_noise", "noise_strong", "Strong noise (0.24 rpm)", strong, ...
        "continuous", 0, Inf, comparisonSeeds()), ...
    describeCase("sensor_noise", "noise_filtered", "Strong noise, filtered", filtered, ...
        "continuous", 0, Inf, comparisonSeeds())];
end

function cases = describeSensorBias()
%DESCRIBESENSORBIAS G: a sensor that is wrong by a constant value from 20 s on.
scenario = findScenario("positive_bias");
scenario.sensor.bias.endTime = Inf;
onePercent = scenario.sensor.bias.value;
percent = [-2 -1 1 2];
names = ["bias_minus_2", "bias_minus_1", "bias_plus_1", "bias_plus_2"];
for index = numel(percent):-1:1
    scenario.sensor.bias.value = percent(index) * onePercent;
    cases(index) = describeCase("sensor_bias", names(index), ...
        sprintf("Sensor %+d %%", percent(index)), scenario, ...
        "continuous", scenario.sensor.bias.startTime, Inf, []);
end
end

function entry = describeCombinedDisturbances()
%DESCRIBECOMBINEDDISTURBANCES H: turbulence, strong noise and 1 % bias together.
entry = describeCase("combined_disturbances", "combined_18", "Turbulence, noise and bias", ...
    findScenario("combined_disturbances"), "continuous", 0, Inf, comparisonSeeds());
end

function seeds = comparisonSeeds()
%COMPARISONSEEDS The same 20 seeds for every random case and every configuration.
% The search used 101 and 102, its validation 201 to 206, and older experiments 1.
seeds = 301:320;
end

function configuration = describeConfiguration(name, label, controllerType, settings, config)
%DESCRIBECONFIGURATION One of the compared controllers with its settings.
configuration = struct("name", name, "label", label, "controllerType", controllerType, ...
    "settings", settings, "config", config);
end

function entry = describeCase(experiment, name, label, scenario, response, ...
    startTime, disturbanceEnd, seeds)
%DESCRIBECASE One wind situation that every configuration must face.
scenario.name = name;
scenario.title = label;
entry = struct("experiment", experiment, "name", name, "label", label, ...
    "scenario", scenario, "response", response, "startTime", startTime, ...
    "disturbanceEnd", disturbanceEnd, "seeds", seeds);
end

function measures = describeMeasures()
%DESCRIBEMEASURES Names, units and groups of the measures in tables and figures.
measures = array2table([ ...
    "SpeedRmse", "Speed error, root mean square", "% of rated", "speed"
    "SpeedMae", "Speed error, mean absolute", "% of rated", "speed"
    "SpeedIae", "Speed error, integrated absolute", "% s", "speed"
    "SpeedIse", "Speed error, integrated square", "%² s", "speed"
    "MaxSpeedError", "Speed error, largest", "% of rated", "speed"
    "MeanSpeedError", "Speed error, mean with sign", "% of rated", "speed"
    "Overshoot", "Overshoot", "% of rated", "transient"
    "Undershoot", "Undershoot", "% of rated", "transient"
    "RiseTime", "Rise time", "s", "transient"
    "PeakTime", "Peak time", "s", "transient"
    "SettlingTime", "Settling time", "s", "transient"
    "RecoveryTime", "Recovery time", "s", "transient"
    "PowerRmse", "Power error, root mean square", "% of rated", "power"
    "MeanPowerError", "Power error, mean with sign", "% of rated", "power"
    "MaxPowerError", "Power error, largest", "% of rated", "power"
    "PowerFluctuation", "Power fluctuation", "% of rated", "power"
    "PowerIae", "Power error, integrated absolute", "% s", "power"
    "PitchTravel", "Blade travel", "°", "pitch"
    "PitchTravelRate", "Blade travel per minute", "°/min", "pitch"
    "MaxPitchRate", "Fastest pitch rate", "°/s", "pitch"
    "MeanPitchRate", "Mean absolute pitch rate", "°/s", "pitch"
    "PitchRateRms", "Pitch rate, root mean square", "°/s", "pitch"
    "PitchAngleSpread", "Pitch angle, standard deviation", "°", "pitch"
    "PitchReversalRate", "Changes of direction per minute", "1/min", "pitch"
    "AngleLimitShare", "Time at an angle limit", "%", "pitch"
    "RateLimitShare", "Time at the fastest pitch rate", "%", "pitch"
    "LimitRequestShare", "Requests at or above the fastest pitch rate", "%", "request"
    "RequestRms", "Requested pitch rate, root mean square", "°/s", "request"
    "RequestTravelRate", "Requested travel per minute", "°/min", "request"], ...
    "VariableNames", ["Name", "Label", "Unit", "Group"]);
end
