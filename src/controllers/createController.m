function controller = createController(type, config, actuatorSettings)
%CREATECONTROLLER Build the pitch controller that the configuration selects.
%   CONTROLLER = CREATECONTROLLER() uses controllerType from simulationConfig.
%   CONTROLLER = CREATECONTROLLER(TYPE) builds the given type: "fuzzy" or
%   "pid". Upper and lower case make no difference.
%   CONTROLLER = CREATECONTROLLER(TYPE, CONFIG) uses changed design values, in
%   the format of fuzzyConfig or pidConfig.
%   CONTROLLER = CREATECONTROLLER(TYPE, CONFIG, ACTUATORSETTINGS) checks their
%   limits against a changed copy of actuatorConfig.
%
%   Both controllers have the same fields and receive the same measurements,
%   so simulateClosedLoop works with either of them without knowing which.

arguments
    type (1,1) string = simulationConfig().controllerType
    config struct {mustBeScalarOrEmpty} = struct.empty
    actuatorSettings (1,1) struct = actuatorConfig()
end

switch lower(type)
    case "fuzzy"
        if isempty(config)
            config = fuzzyConfig();
        end
        controller = createFuzzyController(config, actuatorSettings);
    case "pid"
        if isempty(config)
            config = pidConfig();
        end
        controller = createPidController(config, actuatorSettings);
    otherwise
        error("fuzzyPitch:createController:unknownType", ...
            "There is no controller of type ""%s"". Use ""fuzzy"" or ""pid"".", type);
end
end
