function comparison = compareConfigurations(controllerType, configs, cases, settings)
%COMPARECONFIGURATIONS Rate several settings of one controller in the same cases.
%   COMPARISON = COMPARECONFIGURATIONS(CONTROLLERTYPE, CONFIGS, CASES, SETTINGS)
%   returns a table with one row per configuration and case, with all measures and
%   scores of evaluateCandidate. The first column names the configuration.
%
%   Inputs:
%     controllerType - "pid" or "fuzzy".
%     configs        - Structure with one field per configuration, for example
%                      struct("original", pidConfig(), "tuned", tunedPidConfig()).
%     cases          - For example optimisationConfig().validationCases.
%     settings       - Structure from optimisationConfig.
%
%   It stops with an error if a configuration cannot be simulated in every case,
%   because such a configuration must not be used at all.

arguments
    controllerType (1,1) string
    configs (1,1) struct
    cases (1,:) struct
    settings (1,1) struct
end

comparison = table();
for name = string(fieldnames(configs)).'
    evaluation = evaluateCandidate(controllerType, configs.(name), cases, settings);
    if evaluation.status ~= "valid"
        error("fuzzyPitch:compareConfigurations:unusableConfiguration", ...
            "The configuration ""%s"" is %s: %s", name, evaluation.status, evaluation.reason);
    end
    label = table(repmat(name, height(evaluation.results), 1), 'VariableNames', "Configuration");
    comparison = [comparison; label, evaluation.results]; %#ok<AGROW>
end
end
