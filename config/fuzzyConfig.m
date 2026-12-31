function config = fuzzyConfig()
%FUZZYCONFIG Design values of the fuzzy pitch control system.
%   CONFIG = FUZZYCONFIG() returns the variables, membership functions, rules,
%   inference settings and scaling constants. validateFuzzyConfiguration
%   checks them, and createPitchFIS builds the fuzzy inference system.
%
%   Every value is an initial design choice. None of them is an NREL turbine
%   parameter, and none has been optimised. The reasons are explained in
%   docs/controller_design.
%
%   Fields:
%     systemName - Name of the fuzzy inference system.
%     inference  - Methods that combine rules into one output value.
%     variables  - Two inputs and one output with their membership functions.
%     rules      - The pitch-rate command for each combination of the inputs.
%     scaling    - Constants that connect normalised and physical values.

config.systemName = "WindTurbinePitchController";

% --- Inference methods ---
config.inference.andMethod = "min";
config.inference.orMethod = "max";
config.inference.implicationMethod = "min";
config.inference.aggregationMethod = "max";
config.inference.defuzzificationMethod = "centroid";

% --- Membership functions ---
% The parameters are the corners of each shape on the normalised axis. Every
% function starts where its neighbour peaks, so the memberships of a value
% always add up to 1 and one label blends evenly into the next.
config.variables.speedError = describeVariable("speed_error_norm", [ ...
    describeFunction("Negative", "trapmf", [-1.0 -1.0 -0.6  0.0]), ...
    describeFunction("Zero",     "trimf",  [-0.6  0.0  0.6]), ...
    describeFunction("Positive", "trapmf", [ 0.0  0.6  1.0  1.0])]);

config.variables.errorRate = describeVariable("error_rate_norm", [ ...
    describeFunction("Falling",  "trapmf", [-1.0 -1.0 -0.6  0.0]), ...
    describeFunction("Stable",   "trimf",  [-0.6  0.0  0.6]), ...
    describeFunction("Rising",   "trapmf", [ 0.0  0.6  1.0  1.0])]);

config.variables.pitchRateCommand = describeVariable("pitch_rate_command_norm", [ ...
    describeFunction("DecreaseFast", "trapmf", [-1.0 -1.0 -0.8 -0.4]), ...
    describeFunction("Decrease",     "trimf",  [-0.8 -0.4  0.0]), ...
    describeFunction("Hold",         "trimf",  [-0.4  0.0  0.4]), ...
    describeFunction("Increase",     "trimf",  [ 0.0  0.4  0.8]), ...
    describeFunction("IncreaseFast", "trapmf", [ 0.4  0.8  1.0  1.0])]);

% --- Rules ---
% Each entry is the THEN part of one rule. The rows follow the functions of
% the speed error and the columns those of the error rate, for example:
%   IF the speed error is Positive AND it is Stable THEN IncreaseFast.
% This is a first engineering hypothesis. Its known weaknesses are described in
% docs/controller_design/fuzzy_control_surface_analysis.md.
config.rules.commands = [ ...
%    Falling     Stable          Rising
    "Decrease", "Decrease",     "Hold"; ...          % Negative (too slow)
    "Hold",     "Hold",         "Increase"; ...      % Zero
    "Increase", "IncreaseFast", "IncreaseFast"];     % Positive (too fast)

% Influence of each rule, more than 0 and at most 1. All rules count equally.
config.rules.weights = ones(3, 3);

% --- Scaling constants ---
% 10 % of rated speed, or 1.21 rpm. A Riso controller for a 2 MW turbine also
% reacts more strongly beyond 10 % (Hansen et al., Riso-R-1500, 2005, p. 33).
ratedRotorSpeed = turbineConfig().reference.ratedRotorSpeedRpm * 2 * pi / 60;
config.scaling.maxSpeedError = 0.10 * ratedRotorSpeed;  % rad/s

% About the rotor acceleration right after a sudden wind increase of 2 m/s just
% above rated wind, as experiments/fuzzy_system_design/runScalingRationale.m shows.
config.scaling.maxSpeedErrorRate = 0.05;                % rad/s^2, about 0.48 rpm/s

% The fastest movement of the actuator, so that the fuzzy system can use its
% range but can never ask for more.
config.scaling.pitchRateScaleDeg = actuatorConfig().reference.maxPitchRateDeg; % deg/s
end

function variable = describeVariable(name, membershipFunctions)
%DESCRIBEVARIABLE Describe one normalised input or output.
variable.name = name;
variable.range = [-1 1];
variable.membershipFunctions = membershipFunctions;
end

function membershipFunction = describeFunction(name, type, parameters)
%DESCRIBEFUNCTION Describe one membership function by its corners.
%   A trapezoid (trapmf) has four corners and a triangle (trimf) has three.
membershipFunction.name = name;
membershipFunction.type = type;
membershipFunction.parameters = parameters;
end
