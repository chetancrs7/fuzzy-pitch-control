function config = applyParameters(config, parameters, values)
%APPLYPARAMETERS Copy of a controller configuration with other parameter values.
%   CONFIG = APPLYPARAMETERS(CONFIG, PARAMETERS, VALUES) changes only the values
%   that PARAMETERS names. The configuration functions of the project, such as
%   pidConfig, stay as they are.
%
%   Inputs:
%     config     - Structure in the format of pidConfig or fuzzyConfig.
%     parameters - From optimisationConfig().searches.NAME.parameters.
%     values     - One number for each parameter, within its bounds.

arguments
    config (1,1) struct
    parameters (1,:) struct
    values (1,:) double {mustBeReal, mustBeFinite}
end

if numel(values) ~= numel(parameters)
    error("fuzzyPitch:applyParameters:wrongNumber", ...
        "There are %d parameters, but %d values.", numel(parameters), numel(values));
end
isOutside = values < [parameters.lower] | values > [parameters.upper];
if any(isOutside)
    first = parameters(find(isOutside, 1));
    error("fuzzyPitch:applyParameters:outOfBounds", ...
        "%s must be between %g and %g, but it is %g.", ...
        first.name, first.lower, first.upper, values(find(isOutside, 1)));
end

shape = struct();
for index = 1:numel(parameters)
    path = split(parameters(index).path, ".");
    if path(1) == "shape"
        shape.(path(2)) = values(index);
    else
        path = cellstr(path);
        getfield(config, path{:}); % stops when the path does not exist
        config = setfield(config, path{:}, values(index));
    end
end
if ~isempty(fieldnames(shape))
    config = setMembershipShape(config, shape);
end
end
