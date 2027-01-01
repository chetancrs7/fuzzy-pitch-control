function scenario = findScenario(name)
%FINDSCENARIO Look up a configured scenario by its name.
%   SCENARIO = FINDSCENARIO(NAME) returns one element of
%   simulationConfig().scenarios, which contains the wind scenarios, or of
%   experimentConfig().scenarios, which contains the experiments with turbulence
%   and sensor errors. Change a field of it to study a variation.
%
%   Example:
%     scenario = findScenario("wind_step");
%     scenario.windSpeeds = [14 17];
%   Example: the same scenario with a noisy sensor.
%     scenario.sensor.noise.isEnabled = true;

arguments
    name (1,1) string
end

scenarios = [simulationConfig().scenarios, experimentConfig().scenarios];
isMatch = [scenarios.name] == name;
if ~any(isMatch)
    error("fuzzyPitch:findScenario:unknownScenario", ...
        "There is no scenario called ""%s"". Available: %s.", ...
        name, join([scenarios.name], ", "));
end
scenario = scenarios(isMatch);
end
