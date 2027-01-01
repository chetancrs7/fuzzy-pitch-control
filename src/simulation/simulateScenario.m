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
%   RESULTS is described in simulateClosedLoop. To change more than the models,
%   or to store the run so that it can be repeated, use createExperiment.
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
wind = addTurbulence(wind, scenario.turbulence, turbine.rotorRadius, scenario.duration);
results = simulateClosedLoop(turbine, actuator, controller, wind, scenario.duration, ...
    InitialRotorSpeed=scenario.initialSpeedRatio * turbine.ratedRotorSpeed, ...
    Sensor=createSpeedSensor(scenario.sensor, scenario.duration));
end
