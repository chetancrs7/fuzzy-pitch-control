function config = optimisationConfig()
%OPTIMISATIONCONFIG Goal, scenarios and limits of the controller tuning.
%   CONFIG = OPTIMISATIONCONFIG() returns everything that decides which
%   controller parameters count as better. searchParameters uses it.
%
%   Fields:
%     objective.scales    - The size of each measure that counts as 1 (in the unit
%                           of calculatePerformanceMetrics).
%     objective.weights   - Importance of each measure. The sum is 1.
%     objective.tolerance - Band in which the rotor counts as settled (%).
%     limits              - Conditions that every candidate must meet. They are
%                           checked before the first simulation.
%     tuningCases         - Simulations that the search may see.
%     validationCases     - Simulations that are kept for the selected parameters.
%                           No search may use them.
%     searches            - One structure per search: pid, fuzzyScaling and
%                           fuzzyShape, with the parameters and their bounds.
%
%   Each case has these fields:
%     name, group      - Every group counts the same, however many cases it has.
%     scenario         - In the format of simulationConfig().scenarios.
%     startTime        - Moment of the disturbance (s), see
%                        calculatePerformanceMetrics.
%     hasSettlingTime  - False when the disturbance never ends.
%
%   Each parameter has these fields:
%     name, label, unit - Name in tables, and text for figures.
%     path              - Place in the controller configuration. The paths that
%                         start with "shape" belong to setMembershipShape.
%     lower, upper      - Bounds of the search.
%     isLogarithmic     - Search in factors instead of differences.
%
%   The weights are one reasonable choice and not the only one. The reasons for
%   all values are in docs/controller_design/optimisation_methodology.md.

config.objective = describeObjective();

% --- Conditions for every candidate ---
% At 0.3, each swing has about 14 % of the size of the previous one. This must
% hold at every wind speed, including those that no tuning case contains.
config.limits.minDampingRatio = 0.3;            % PID controller only
config.limits.dampingWindSpeeds = 12:25;        % m/s
% Degree to which two neighbouring membership functions are true where they cross.
% It is 0.5 in the original design. Near 0 there is a gap, near 1 no difference.
config.limits.overlapRange = [0.25 0.75];

config.tuningCases = describeTuningCases();
config.validationCases = describeValidationCases();

config.searches.pid = describePidSearch();
config.searches.fuzzyScaling = describeFuzzyScalingSearch();
config.searches.fuzzyShape = describeFuzzyShapeSearch();
end

function objective = describeObjective()
%DESCRIBEOBJECTIVE Scales and weights of the six parts of the score.
% A scale is a size that is ordinary for this turbine. It makes percent, seconds
% and degrees comparable, and is the same for both controllers and all cases.
objective.scales.speed = 1;             % %, root mean square error, as the tolerance
objective.scales.overshoot = 3;         % %, both controllers after 2 m/s more wind
objective.scales.settling = 10;         % s, follows from NREL's design goal for this turbine
objective.scales.power = 1;             % %, standard deviation
objective.scales.pitchActivity = 15;    % deg/min, both controllers in 10 % turbulence
objective.scales.limits = 20;           % % of the time at the fastest pitch rate

% Two thirds for the quality of the control, one third for the blades.
objective.weights.speed = 0.30;
objective.weights.overshoot = 0.15;
objective.weights.settling = 0.10;
objective.weights.power = 0.10;
objective.weights.pitchActivity = 0.25;
objective.weights.limits = 0.10;

objective.tolerance = 1;                % % of the reference speed
end

function cases = describeTuningCases()
%DESCRIBETUNINGCASES Five kinds of wind and measurement, 325 s in total.
% The runs are short, because a search repeats them hundreds of times.
constant = findScenario("steady_state");
constant.duration = 25;
step = findScenario("wind_step");
step.duration = 35;
ramp = findScenario("wind_ramp");
ramp.duration = 65;
turbulent = findScenario("turbulent_wind");
turbulent.duration = 60;
noisy = findScenario("sensor_noise");
noisy.duration = 40;

% Two seeds for everything random, so that no candidate wins by one lucky wind.
cases = [ ...
    describeCase("constant_wind", "constant", constant, 0, true), ...
    describeCase("wind_step", "step", step, step.startTime, true), ...
    describeCase("wind_ramp", "ramp", ramp, ramp.startTime, true), ...
    describeCase("turbulence_a", "turbulence", useSeed(turbulent, 101), 0, false), ...
    describeCase("turbulence_b", "turbulence", useSeed(turbulent, 102), 0, false), ...
    describeCase("noise_a", "noise", useSeed(noisy, 101), 0, false), ...
    describeCase("noise_b", "noise", useSeed(noisy, 102), 0, false)];
end

function cases = describeValidationCases()
%DESCRIBEVALIDATIONCASES Other wind speeds, directions, seeds and combinations.
decrease = findScenario("wind_decrease");
changes = findScenario("multiple_wind_changes");

lowWind = findScenario("wind_step");            % the blades have the least effect here
lowWind.windSpeeds = [14 12];
highWind = findScenario("wind_step");           % and the most effect here
highWind.windSpeeds = [22 24];

turbulent16 = findScenario("turbulent_wind");
turbulent16.windSpeeds = 16;
turbulent16.duration = 120;
turbulent20 = turbulent16;
turbulent20.windSpeeds = 20;

noisy14 = findScenario("sensor_noise");
noisy14.windSpeeds = 14;
noisy14.duration = 60;
noisy22 = noisy14;
noisy22.windSpeeds = 22;
filtered = findScenario("sensor_filter");
filtered.duration = 60;
combined = findScenario("combined_disturbances");
combined.duration = 200;

cases = [ ...
    describeCase("wind_decrease", "decrease", decrease, decrease.startTime, true), ...
    describeCase("several_changes", "several_changes", changes, changes.startTime(1), false), ...
    describeCase("step_low_wind", "other_steps", lowWind, lowWind.startTime, true), ...
    describeCase("step_high_wind", "other_steps", highWind, highWind.startTime, true), ...
    describeCase("turbulence_16_a", "turbulence", useSeed(turbulent16, 201), 0, false), ...
    describeCase("turbulence_16_b", "turbulence", useSeed(turbulent16, 202), 0, false), ...
    describeCase("turbulence_20_a", "turbulence", useSeed(turbulent20, 203), 0, false), ...
    describeCase("turbulence_20_b", "turbulence", useSeed(turbulent20, 204), 0, false), ...
    describeCase("noise_14", "noise", useSeed(noisy14, 201), 0, false), ...
    describeCase("noise_22", "noise", useSeed(noisy22, 202), 0, false), ...
    describeCase("filtered_noise", "filtered_noise", useSeed(filtered, 203), 0, false), ...
    describeCase("combined_a", "combined", useSeed(combined, 205), 0, false), ...
    describeCase("combined_b", "combined", useSeed(combined, 206), 0, false)];
end

function search = describePidSearch()
%DESCRIBEPIDSEARCH The four parameters of the PID controller.
% NREL's design goal (0.6 rad/s, damping 0.7) gives Kp from 12 to 73, Ki from 0.7
% to 3.9 and Kd from 11 to 152 between 25 and 12 m/s, see calculatePidGains. The
% bounds are about half the smallest and twice the largest of these values.
% The filter time starts at two time steps. At 1 s, it is so close to the 1.7 s of
% the control loop (1 / 0.6 rad/s) that the derivative comes too late.
search.controllerType = "pid";
search.parameters = [ ...
    describeParameter("Kp", "Proportional gain Kp", "°/s per rad/s", ...
        "gains.proportional", 6, 150, true), ...
    describeParameter("Ki", "Integral gain Ki", "°/s per rad", ...
        "gains.integral", 0.3, 8, true), ...
    describeParameter("Kd", "Derivative gain Kd", "°/s per rad/s²", ...
        "gains.derivative", 5, 300, true), ...
    describeParameter("FilterTime", "Derivative filter time", "s", ...
        "derivativeFilterTime", 0.025, 1, true)];
% Most samples cost nothing, because their swings would not die out quickly enough.
search.sampleCount = 400;
search.refinementCount = 150;
search.seed = 1;
end

function search = describeFuzzyScalingSearch()
%DESCRIBEFUZZYSCALINGSEARCH The three scaling constants of the fuzzy controller.
search.controllerType = "fuzzy";
ratedSpeed = turbineConfig().reference.ratedRotorSpeedRpm * 2 * pi / 60;
fastestRateDeg = actuatorConfig().reference.maxPitchRateDeg;
% Speed error: at 3 %, the strongest reaction already starts just outside the
% tolerance. At 30 %, the rotor never gets near it.
% Trend: a wind step of 2 m/s causes 0.05 rad/s². The upper bound is the spread of
% the trend that the strong sensor noise of the experiments causes.
% Output: the actuator sets the upper bound. The lower one still follows the
% fastest ramps, which need up to 0.8 deg/s.
search.parameters = [ ...
    describeParameter("MaxSpeedError", "Speed error scale", "rad/s", ...
        "scaling.maxSpeedError", 0.03 * ratedSpeed, 0.30 * ratedSpeed, true), ...
    describeParameter("MaxErrorRate", "Error rate scale", "rad/s²", ...
        "scaling.maxSpeedErrorRate", 0.01, 3, true), ...
    describeParameter("PitchRateScale", "Output scale", "°/s", ...
        "scaling.pitchRateScaleDeg", 2, fastestRateDeg, true)];
search.sampleCount = 60;
search.refinementCount = 40;
search.seed = 1;
end

function search = describeFuzzyShapeSearch()
%DESCRIBEFUZZYSHAPESEARCH Six numbers that describe all membership functions.
% setMembershipShape explains them. They keep the shapes symmetric, in order and
% without gaps. The corner at 0.6 of both inputs is not in the list, because moving
% it has exactly the same effect as changing the input scale.
search.controllerType = "fuzzy";
search.parameters = [ ...
    describeParameter("ErrorZeroWidth", "Speed error: half width of Zero", "-", ...
        "shape.errorZeroWidth", 0.3, 0.9, false), ...
    describeParameter("ErrorOuterStart", "Speed error: start of Positive", "-", ...
        "shape.errorOuterStart", 0, 0.3, false), ...
    describeParameter("RateZeroWidth", "Error rate: half width of Stable", "-", ...
        "shape.rateZeroWidth", 0.3, 0.9, false), ...
    describeParameter("RateOuterStart", "Error rate: start of Rising", "-", ...
        "shape.rateOuterStart", 0, 0.3, false), ...
    describeParameter("SlowPosition", "Output: centre of Increase", "-", ...
        "shape.slowPosition", 0.1, 0.6, false), ...
    describeParameter("FastPosition", "Output: corner of IncreaseFast", "-", ...
        "shape.fastPosition", 0.5, 0.95, false)];
search.sampleCount = 60;
search.refinementCount = 60;
search.seed = 1;
end

function parameter = describeParameter(name, label, unit, path, lower, upper, isLogarithmic)
%DESCRIBEPARAMETER One number that a search may change.
parameter = struct("name", name, "label", label, "unit", unit, "path", path, ...
    "lower", lower, "upper", upper, "isLogarithmic", isLogarithmic);
end

function entry = describeCase(name, group, scenario, startTime, hasSettlingTime)
%DESCRIBECASE One simulation that is part of a score.
scenario.name = name;
entry = struct("name", name, "group", group, "scenario", scenario, ...
    "startTime", startTime, "hasSettlingTime", hasSettlingTime);
end

function scenario = useSeed(scenario, seed)
%USESEED Use one seed for all random parts. Their streams remain independent.
scenario.turbulence.seed = seed;
scenario.sensor.noise.seed = seed;
end
