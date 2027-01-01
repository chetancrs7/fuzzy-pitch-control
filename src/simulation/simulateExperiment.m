function results = simulateExperiment(experiment)
%SIMULATEEXPERIMENT Run the simulation that an experiment describes.
%   RESULTS = SIMULATEEXPERIMENT(EXPERIMENT) builds the turbine, the actuator,
%   the controller, the wind and the speed sensor from a structure that
%   createExperiment returned or saveSimulationResult stored, and simulates them
%   in the closed loop. No other setting is read, and all random numbers follow
%   from the seeds in EXPERIMENT. The same experiment always gives the same result.
%
%   RESULTS is described in simulateClosedLoop, and describeSignals lists every
%   signal with its unit. validateResults has checked it.
%
%   Example: repeat a stored simulation.
%     stored = load(filePath);
%     results = simulateExperiment(stored.experiment);

arguments
    experiment (1,1) struct
end

validateExperiment(experiment);
turbine = getTurbineParameters(experiment.turbineConfig);
actuator = getPitchActuatorParameters(experiment.actuatorConfig);
controller = createController(experiment.controllerType, experiment.controllerConfig, ...
    experiment.actuatorConfig);
wind = createExperimentWind(experiment.wind, turbine.rotorRadius, experiment.duration);
sensor = createSpeedSensor();
if isfield(experiment, "sensor") % missing in files from before sensor errors existed
    sensor = createSpeedSensor(experiment.sensor, experiment.duration);
end

results = simulateClosedLoop(turbine, actuator, controller, wind, experiment.duration, ...
    TimeStep=experiment.timeStep, ...
    ReferenceRotorSpeed=experiment.referenceRotorSpeed, ...
    InitialRotorSpeed=experiment.initialRotorSpeed, ...
    InitialPitchAngle=experiment.initialPitchAngle, ...
    Sensor=sensor);
validateResults(results);
end
