% How much does the selected controller depend on the weights of the goal?
%
% The weights are a decision and not a fact. This script rates all stored candidates
% again with other weights. That needs no simulation, because the studies contain
% every measure. Run the three searches first.
%
%   balanced       - the weights of optimisationConfig
%   speed first    - 85 % for speed, overshoot, settling and power, 15 % for the blades
%   blades first   - 35 % and 65 %
%
% Output: results/tables/optimisation_weights.csv and one trade-off figure per study.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

settings = optimisationConfig();
bladeParts = ["pitchActivity", "limits"];
variants = struct("Name", {"balanced", "speed first", "blades first"}, "BladeShare", {NaN, 0.15, 0.65});

sensitivity = table();
studyLabels = struct("pid", "PID controller", "fuzzy_scaling", "fuzzy scaling", ...
    "fuzzy_shape", "fuzzy membership functions");
for studyName = string(fieldnames(studyLabels)).'
    study = loadStudy(studyName);
    names = [study.search.parameters.name];
    for variant = variants
        objective = settings.objective;
        if ~isnan(variant.BladeShare)
            objective.weights = shiftWeights(objective.weights, bladeParts, variant.BladeShare);
        end
        scores = rescoreCandidates(study, objective);
        [~, best] = min(scores);
        measures = averageMeasures(study.results{best}, ["SpeedRmse", "Overshoot", "PitchTravelRate"]);
        values = join(compose("%s %.3g", names.', study.history{best, names}.'), ", ");
        sensitivity = [sensitivity; table(studyName, variant.Name, best, scores(1), scores(best), ...
            measures(1), measures(2), measures(3), values, 'VariableNames', ["Study", "Weights", ...
            "Candidate", "OriginalScore", "BestScore", "SpeedRmse", "Overshoot", "PitchTravelRate", ...
            "Values"])]; %#ok<AGROW>
    end
    figureHandle = plotTradeOff(study, "Speed error and blade movement: " + studyLabels.(studyName));
    saveProjectFigure("optimisation_tradeoff_" + studyName, figureHandle);
    close(figureHandle);
end
projectRoot = fileparts(fileparts(fileparts(which("getTurbineParameters"))));
writetable(sensitivity, fullfile(projectRoot, "results", "tables", "optimisation_weights.csv"));
disp(sensitivity);

function weights = shiftWeights(weights, bladeParts, bladeShare)
%SHIFTWEIGHTS Give the blades another share, and keep the ratios within each half.
names = string(fieldnames(weights)).';
currentShare = sum(arrayfun(@(name) weights.(name), bladeParts));
for name = names
    if ismember(name, bladeParts)
        weights.(name) = weights.(name) * bladeShare / currentShare;
    else
        weights.(name) = weights.(name) * (1 - bladeShare) / (1 - currentShare);
    end
end
end
