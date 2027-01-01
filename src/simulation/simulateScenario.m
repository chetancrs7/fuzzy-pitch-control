function results = simulateScenario(scenario, controller, turbine, actuator)
%SIMULATESCENARIO Run one configured wind scenario in the closed loop.
%   RESULTS = SIMULATESCENARIO(SCENARIO) simulates the NREL turbine and its
%   pitch actuator with the controller that simulationConfig selects.
%   RESULTS = SIMULATESCENARIO(SCENARIO, CONTROLLER) uses the given controller.
%   RESULTS = SIMULATESCENARIO(..., TURBINE, ACTUATOR) uses changed models.
%
%   Inputs:
%     scenario   - One element of simulationConfig().scenarios, or its name.
%     controller - From createController, createFuzzyController or
%                  createPidController.
%     turbine    - Structure from getTurbineParameters.
%     actuator   - Structure from getPitchActuatorParameters.
%
%   RESULTS is described in simulateClosedLoop.
%
%   Example:
%     results = simulateScenario("wind_step", createController("pid"));
%     plot(results.time, results.rotorSpeedRpm)

arguments
    scenario (1,1) {mustBeA(scenario, ["struct", "string"])}
    controller (1,1) struct = createController()
    turbine (1,1) struct = getTurbineParameters()
    actuator (1,1) struct = getPitchActuatorParameters()
end

if isstring(scenario)
    scenario = findScenario(scenario);
end

wind = createWindProfile(scenario.windType, scenario.windSpeeds, ...
    StartTime=scenario.startTime, RampDuration=scenario.rampDuration);
results = simulateClosedLoop(turbine, actuator, controller, wind, scenario.duration, ...
    InitialRotorSpeed=scenario.initialSpeedRatio * turbine.ratedRotorSpeed);
end

function scenario = findScenario(name)
%FINDSCENARIO Look up a scenario by its name.
scenarios = simulationConfig().scenarios;
isMatch = [scenarios.name] == name;
if ~any(isMatch)
    error("fuzzyPitch:simulateScenario:unknownScenario", ...
        "There is no scenario called ""%s"". Available: %s.", ...
        name, join([scenarios.name], ", "));
end
scenario = scenarios(isMatch);
end
