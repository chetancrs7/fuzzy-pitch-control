function values = readParameters(config, parameters)
%READPARAMETERS Current values of the tuning parameters in a configuration.
%   VALUES = READPARAMETERS(CONFIG, PARAMETERS) returns a row with one number for
%   each parameter. CONFIG has the format of pidConfig or fuzzyConfig, and
%   PARAMETERS comes from optimisationConfig().searches.NAME.parameters.

arguments
    config (1,1) struct
    parameters (1,:) struct
end

values = zeros(1, numel(parameters));
for index = 1:numel(parameters)
    path = split(parameters(index).path, ".");
    if path(1) == "shape"
        shape = getMembershipShape(config);
        values(index) = shape.(path(2));
    else
        path = cellstr(path);
        values(index) = getfield(config, path{:});
    end
end
end
