function checkIdenticalConditions(experiments, results)
%CHECKIDENTICALCONDITIONS Stop when a comparison would be unfair.
%   CHECKIDENTICALCONDITIONS(EXPERIMENTS) compares the descriptions of several
%   experiments. Only the controller and its settings may differ. Turbine, actuator,
%   limits, wind, sensor, seeds, start values, reference, duration and time step
%   must be exactly the same.
%   CHECKIDENTICALCONDITIONS(EXPERIMENTS, RESULTS) also compares what happened. RESULTS
%   is a cell array with one structure from simulateExperiment for each experiment.
%   Every simulation must have received the same wind and the same measurement
%   errors at every moment, and must have started in the same state. Empty elements
%   are skipped. When a simulation stopped early, the time before is compared.

arguments
    experiments (1,:) struct {mustBeNonempty}
    results (1,:) cell = {}
end

shared = rmfield(experiments, ["controllerType", "controllerConfig"]);
for name = string(fieldnames(shared)).'
    for index = 2:numel(shared)
        if ~isequaln(shared(index).(name), shared(1).(name))
            stopComparison(name);
        end
    end
end

results = results(~cellfun(@isempty, results));
if isempty(results)
    return
end
rowCount = min(cellfun(@(run) numel(run.time), results));
reference = results{1};
for index = 2:numel(results)
    run = results{index};
    for name = ["time", "windSpeed", "sensorNoise", "sensorBias", "isFilterActive", "referenceRotorSpeed"]
        if ~isequal(run.(name)(1:rowCount), reference.(name)(1:rowCount))
            stopComparison(name);
        end
    end
    for name = ["rotorSpeed", "pitchAngle"]
        if run.(name)(1) ~= reference.(name)(1)
            stopComparison("start value of " + name);
        end
    end
end
end

function stopComparison(name)
%STOPCOMPARISON Say which condition differs between the controllers.
error("fuzzyPitch:checkIdenticalConditions:differentConditions", ...
    "The controllers would not face the same conditions. Different: %s.", name);
end
