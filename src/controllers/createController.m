function controller = createController(type)
%CREATECONTROLLER Build the pitch controller that the configuration selects.
%   CONTROLLER = CREATECONTROLLER() uses controllerType from simulationConfig.
%   CONTROLLER = CREATECONTROLLER(TYPE) builds the given type: "fuzzy" or
%   "pid". Upper and lower case make no difference.
%
%   Both controllers have the same fields and receive the same measurements,
%   so simulateClosedLoop works with either of them without knowing which.
%   Call createFuzzyController or createPidController directly to use changed
%   design values.

arguments
    type (1,1) string = simulationConfig().controllerType
end

switch lower(type)
    case "fuzzy"
        controller = createFuzzyController();
    case "pid"
        controller = createPidController();
    otherwise
        error("fuzzyPitch:createController:unknownType", ...
            "There is no controller of type ""%s"". Use ""fuzzy"" or ""pid"".", type);
end
end
