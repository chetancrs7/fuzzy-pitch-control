function experiments = createComparisonExperiments(item, configurations, seed)
%CREATECOMPARISONEXPERIMENTS The same experiment once for every controller.
%   EXPERIMENTS = CREATECOMPARISONEXPERIMENTS(ITEM, CONFIGURATIONS) returns one
%   structure from createExperiment for each configuration. They differ only in the
%   controller and its settings.
%   EXPERIMENTS = CREATECOMPARISONEXPERIMENTS(ITEM, CONFIGURATIONS, SEED) uses SEED
%   for the turbulence and for the sensor noise. Their random numbers remain
%   independent of each other. NaN keeps the seeds of the scenario.
%
%   Inputs:
%     item           - One element of comparisonConfig().cases.
%     configurations - For example comparisonConfig().configurations.

arguments
    item (1,1) struct
    configurations (1,:) struct {mustBeNonempty}
    seed (1,1) double = NaN
end

scenario = item.scenario;
if ~isnan(seed)
    scenario.turbulence.seed = seed;
    scenario.sensor.noise.seed = seed;
end
for index = numel(configurations):-1:1
    experiments(index) = createExperiment(scenario, configurations(index).controllerType, ...
        ControllerConfig=configurations(index).config);
end
checkIdenticalConditions(experiments);
end
