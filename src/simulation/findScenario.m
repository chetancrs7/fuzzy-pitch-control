function scenario = findScenario(name)
%FINDSCENARIO Look up a configured wind scenario by its name.
%   SCENARIO = FINDSCENARIO(NAME) returns one element of
%   simulationConfig().scenarios. Change a field of it to study a variation.
%
%   Example:
%     scenario = findScenario("wind_step");
%     scenario.windSpeeds = [14 17];

arguments
    name (1,1) string
end

scenarios = simulationConfig().scenarios;
isMatch = [scenarios.name] == name;
if ~any(isMatch)
    error("fuzzyPitch:findScenario:unknownScenario", ...
        "There is no scenario called ""%s"". Available: %s.", ...
        name, join([scenarios.name], ", "));
end
scenario = scenarios(isMatch);
end
