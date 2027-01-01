function validateFuzzyConfiguration(config, actuatorSettings)
%VALIDATEFUZZYCONFIGURATION Stop when a fuzzy design value cannot be used.
%   VALIDATEFUZZYCONFIGURATION(CONFIG) checks a structure in the format of
%   fuzzyConfig and returns nothing. It needs no toolbox. Call it once after
%   changing a value and not at every simulation step.
%   VALIDATEFUZZYCONFIGURATION(CONFIG, ACTUATORSETTINGS) compares the output
%   scale with a changed copy of actuatorConfig.
%
%   It checks that
%     - no value is missing,
%     - the inference methods are known,
%     - every variable uses the range from -1 to 1,
%     - every membership function has a valid shape,
%     - neighbouring functions overlap and cover the whole range,
%     - there is one rule with a known command and a usable weight for each
%       combination of the inputs, and
%     - the scaling constants are positive and the output scale does not
%       exceed the highest pitch rate of the actuator.

arguments
    config (1,1) struct
    actuatorSettings (1,1) struct = actuatorConfig()
end

requireFields(config, ["systemName", "inference", "variables", "rules", "scaling"], "config");
checkInference(config.inference);

variableNames = ["speedError", "errorRate", "pitchRateCommand"];
requireFields(config.variables, variableNames, "variables");
for name = variableNames
    checkVariable(config.variables.(name), "variables." + name);
end
checkRules(config.rules, config.variables);
checkScaling(config.scaling, actuatorSettings);
end

function checkInference(inference)
%CHECKINFERENCE Compare every method with those that the toolbox knows.
known.andMethod = ["min", "prod"];
known.orMethod = ["max", "probor"];
known.implicationMethod = ["min", "prod"];
known.aggregationMethod = ["max", "sum", "probor"];
known.defuzzificationMethod = ["centroid", "bisector", "mom", "lom", "som"];

names = string(fieldnames(known)).';
requireFields(inference, names, "inference");
for name = names
    if ~isTextScalar(inference.(name)) || ~ismember(inference.(name), known.(name))
        rejectValue("inference.%s must be one of: %s.", name, join(known.(name), ", "));
    end
end
end

function checkVariable(variable, label)
%CHECKVARIABLE Check one input or output and its membership functions.
requireFields(variable, ["name", "range", "membershipFunctions"], label);
if ~isequal(variable.range, [-1 1])
    rejectValue("%s.range must be [-1 1], because all variables are normalised.", label);
end

functions = variable.membershipFunctions;
requireFields(functions, ["name", "type", "parameters"], label + ".membershipFunctions");
for index = 1:numel(functions)
    checkShape(functions(index), variable.range, label);
end
if numel(unique([functions.name])) < numel(functions)
    rejectValue("%s uses a membership function name twice.", label);
end
checkCoverage(functions, variable.range, label);
end

function checkShape(membershipFunction, range, label)
%CHECKSHAPE Check the type and the corners of one membership function.
cornerCount = struct("trimf", 3, "trapmf", 4);
if ~isTextScalar(membershipFunction.name) || ~isTextScalar(membershipFunction.type) || ...
        ~isfield(cornerCount, membershipFunction.type)
    rejectValue("%s needs a name and the type trimf or trapmf for every function.", label);
end

corners = membershipFunction.parameters;
isUsable = isnumeric(corners) && isreal(corners) && isrow(corners) && ...
    numel(corners) == cornerCount.(membershipFunction.type) && all(isfinite(corners)) && ...
    issorted(corners) && corners(1) < corners(end) && ...
    corners(1) >= range(1) && corners(end) <= range(2);
if ~isUsable
    rejectValue("%s: %s needs %d corners in increasing order within the range.", ...
        label, membershipFunction.name, cornerCount.(membershipFunction.type));
end
end

function checkCoverage(functions, range, label)
%CHECKCOVERAGE Make sure that every value belongs to at least one function.
%   The functions must be listed from left to right. The outer ones must
%   reach full membership at the ends of the range, where clipped values are.
first = functions(1).parameters;
last = functions(end).parameters;
if first(2) > range(1) || last(end - 1) < range(2)
    rejectValue("%s: the outer functions must reach 1 at both ends of the range.", label);
end
for index = 2:numel(functions)
    left = functions(index - 1);
    right = functions(index);
    if right.parameters(1) < left.parameters(1) || right.parameters(1) >= left.parameters(end)
        rejectValue("%s: %s and %s must be in order and overlap.", label, left.name, right.name);
    end
end
end

function checkRules(rules, variables)
%CHECKRULES Check that every combination of the inputs has one usable rule.
requireFields(rules, ["commands", "weights"], "rules");
rowCount = numel(variables.speedError.membershipFunctions);
columnCount = numel(variables.errorRate.membershipFunctions);
if ~isstring(rules.commands) || ~isequal(size(rules.commands), [rowCount, columnCount])
    rejectValue("rules.commands must be a %d-by-%d string array.", rowCount, columnCount);
end

knownCommands = [variables.pitchRateCommand.membershipFunctions.name];
if ~all(ismember(rules.commands, knownCommands), "all")
    rejectValue("rules.commands may only contain: %s.", join(knownCommands, ", "));
end

weights = rules.weights;
if ~isnumeric(weights) || ~isreal(weights) || ...
        ~isequal(size(weights), [rowCount, columnCount]) || ...
        ~all(weights > 0 & weights <= 1, "all")
    rejectValue("rules.weights must be a %d-by-%d array of numbers above 0 and up to 1.", ...
        rowCount, columnCount);
end
end

function checkScaling(scaling, actuatorSettings)
%CHECKSCALING Check the constants that connect to physical values.
names = ["maxSpeedError", "maxSpeedErrorRate", "pitchRateScaleDeg"];
requireFields(scaling, names, "scaling");
for name = names
    value = scaling.(name);
    if ~(isnumeric(value) && isreal(value) && isscalar(value) && isfinite(value) && value > 0)
        rejectValue("scaling.%s must be one finite number above zero.", name);
    end
end

highestPitchRateDeg = actuatorSettings.reference.maxPitchRateDeg;
if scaling.pitchRateScaleDeg > highestPitchRateDeg
    rejectValue("scaling.pitchRateScaleDeg must not exceed the actuator limit of %g deg/s.", ...
        highestPitchRateDeg);
end
end

function requireFields(value, names, label)
%REQUIREFIELDS Name the first missing value.
for name = names
    if ~isstruct(value) || isempty(value) || ~isfield(value, name)
        error("fuzzyPitch:validateFuzzyConfiguration:missingValue", ...
            "The fuzzy configuration has no value for %s.%s.", label, name);
    end
end
end

function isText = isTextScalar(value)
%ISTEXTSCALAR True for one string that is not empty.
isText = isstring(value) && isscalar(value) && strlength(value) > 0;
end

function rejectValue(message, varargin)
%REJECTVALUE Report a value that cannot be used.
error("fuzzyPitch:validateFuzzyConfiguration:invalidValue", message, varargin{:});
end
