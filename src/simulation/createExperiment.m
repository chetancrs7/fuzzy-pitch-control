function experiment = createExperiment(scenario, controllerType, options)
%CREATEEXPERIMENT Complete description of one closed-loop simulation.
%   EXPERIMENT = CREATEEXPERIMENT(SCENARIO) combines a scenario with the
%   controller that simulationConfig selects and with the project settings.
%   EXPERIMENT = CREATEEXPERIMENT(SCENARIO, CONTROLLERTYPE) chooses "fuzzy" or
%   "pid". Everything else is the same for both.
%
%   Inputs:
%     scenario       - Name of a scenario in simulationConfig or experimentConfig,
%                      or a changed copy from findScenario. It also contains the
%                      turbulence of the wind and the errors of the speed sensor.
%     controllerType - Upper and lower case make no difference.
%
%   Optional name-value inputs, which replace the project values:
%     Duration            - Simulated time (s). Default: from the scenario.
%     TimeStep            - Time between controller updates (s).
%     ReferenceRotorSpeed - Speed to hold (rad/s). Default: rated speed.
%     InitialRotorSpeed   - (rad/s) Default: from the scenario.
%     InitialPitchAngle   - (rad) Default: the angle that balances the initial
%                           wind at rated speed.
%     ControllerConfig    - Changed copy of fuzzyConfig or pidConfig.
%     ActuatorConfig      - Changed copy of actuatorConfig.
%     TurbineConfig       - Changed copy of turbineConfig.
%   With a slower actuator, the output limit of the PID controller follows it.
%   The fuzzy controller needs a smaller output scale in ControllerConfig. This
%   changes every command, so it does not happen by itself.
%
%   EXPERIMENT contains only numbers, text and structures, and every value that
%   influences the result. simulateExperiment needs nothing else, so a saved
%   experiment can be repeated later, even if the project settings have changed.
%
%   Example:
%     experiment = createExperiment("wind_step", "pid", Duration=30);
%     results = simulateExperiment(experiment);

arguments
    scenario (1,1) {mustBeA(scenario, ["struct", "string"])}
    controllerType (1,1) string = simulationConfig().controllerType
    options.Duration (1,1) double
    options.TimeStep (1,1) double = simulationConfig().timeStep
    options.ReferenceRotorSpeed (1,1) double
    options.InitialRotorSpeed (1,1) double
    options.InitialPitchAngle (1,1) double
    options.ControllerConfig (1,1) struct
    options.ActuatorConfig (1,1) struct = actuatorConfig()
    options.TurbineConfig (1,1) struct = turbineConfig()
end

if isstring(scenario)
    scenario = findScenario(scenario);
end
neededFields = string(fieldnames(simulationConfig().scenarios)).';
if ~all(isfield(scenario, neededFields))
    error("fuzzyPitch:createExperiment:incompleteScenario", ...
        "A scenario needs the fields %s. Start from a copy made by findScenario.", ...
        join(neededFields, ", "));
end
turbine = getTurbineParameters(options.TurbineConfig);

experiment.name = scenario.name;
experiment.title = scenario.title;
experiment.wind = struct("type", scenario.windType, "windSpeeds", scenario.windSpeeds, ...
    "startTime", scenario.startTime, "rampDuration", scenario.rampDuration, ...
    "turbulence", scenario.turbulence);
experiment.sensor = scenario.sensor;
experiment.duration = scenario.duration;
if isfield(options, "Duration")
    experiment.duration = options.Duration;
end
experiment.timeStep = options.TimeStep;
experiment.referenceRotorSpeed = turbine.ratedRotorSpeed;
experiment.initialRotorSpeed = scenario.initialSpeedRatio * turbine.ratedRotorSpeed;
if ~isfield(options, "InitialPitchAngle")
    initialWindSpeed = scenario.windSpeeds(1);
    validateTurbulenceConfiguration(scenario.turbulence);
    if scenario.turbulence.isEnabled
        wind = createExperimentWind(experiment.wind, turbine.rotorRadius, experiment.duration);
        initialWindSpeed = wind.valueAt(0);
    end
    options.InitialPitchAngle = findSteadyPitchAngle(turbine, initialWindSpeed);
end
experiment.initialPitchAngle = options.InitialPitchAngle;
experiment.controllerType = lower(controllerType);
if ~isfield(options, "ControllerConfig")
    options.ControllerConfig = getControllerConfig(experiment.controllerType, options.ActuatorConfig);
end
experiment.controllerConfig = options.ControllerConfig;
experiment.actuatorConfig = options.ActuatorConfig;
experiment.turbineConfig = options.TurbineConfig;

if isfield(options, "ReferenceRotorSpeed")
    experiment.referenceRotorSpeed = options.ReferenceRotorSpeed;
end
if isfield(options, "InitialRotorSpeed")
    experiment.initialRotorSpeed = options.InitialRotorSpeed;
end

validateExperiment(experiment);
end

function config = getControllerConfig(type, actuatorSettings)
%GETCONTROLLERCONFIG Design values of the project for one type of controller.
switch type
    case "fuzzy"
        config = fuzzyConfig();
    case "pid"
        % The integral must stop at the limit of the actuator that is used.
        config = pidConfig();
        config.outputLimitDeg = min(config.outputLimitDeg, actuatorSettings.reference.maxPitchRateDeg);
    otherwise
        error("fuzzyPitch:createExperiment:unknownController", ...
            "There is no controller of type ""%s"". Use ""fuzzy"" or ""pid"".", type);
end
end
