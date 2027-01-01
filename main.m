function main()
%MAIN Main entry point of the project.
%   MAIN initialises the project, then reports its stage, the available
%   MathWorks products and whether the foundation is ready.
%
%   The closed loop and each of its parts have their own experiments. MAIN
%   prints the commands that start them.

clc

% Another startup.m may exist on the user's path. MATLAB looks in the current
% folder before the path, so switching to the project folder guarantees that
% the right file runs. The original folder is restored when main finishes.
originalFolder = cd(fileparts(mfilename('fullpath')));
restoreFolder = onCleanup(@() cd(originalFolder));

projectInfo = startup();
products = projectInfo.environment.products;

fprintf("\nProject: %s\n", projectInfo.config.projectName);
fprintf("Stage:   %s\n", projectInfo.config.currentStage);

fprintf("\nEnvironment\n");
fprintf("  %-24s %-8s %-9s %s\n", "Product", "Version", "Needed", "Status");
fprintf("  %-24s %-8s %-9s %s\n", ...
    "MATLAB", projectInfo.environment.matlabRelease, "Required", "Available");
for row = 1:height(products)
    if products.IsRequired(row)
        need = "Required";
    else
        need = "Optional";
    end
    fprintf("  %-24s %-8s %-9s %s\n", ...
        products.Name(row), products.Version(row), need, products.Status(row));
end

if ~isempty(projectInfo.missingFolders)
    fprintf("\nProject foundation: NOT READY\n");
    fprintf("Missing source folders: %s\n", join(projectInfo.missingFolders, ", "));
    return
end

fprintf("\nProject foundation: READY\n");
blockingProducts = products.Name(products.IsRequired & ~products.IsAvailable);
if ~isempty(blockingProducts)
    fprintf("Install to use the parts that need it: %s\n", ...
        join(blockingProducts, ", "));
end
fprintf("The fuzzy or the PID controller regulates the turbine in a closed loop. Run them with:\n");
fprintf("  run(""experiments/fuzzy_closed_loop/runAllClosedLoopExperiments.m"")\n");
fprintf("  run(""experiments/pid_controller/runAllPidExperiments.m"")\n");
fprintf("Run every scenario with both controllers, and check the simulation itself:\n");
fprintf("  run(""experiments/closed_loop_validation/runAllValidationExperiments.m"")\n");
fprintf("Run both controllers with turbulent wind and an inexact speed sensor:\n");
fprintf("  run(""experiments/runAllDisturbanceExperiments.m"")\n");
fprintf("The experiments of the single parts are:\n");
fprintf("  run(""experiments/turbine_verification/runAllTurbineExperiments.m"")\n");
fprintf("  run(""experiments/actuator_verification/runAllActuatorExperiments.m"")\n");
fprintf("  run(""experiments/fuzzy_system_design/runAllFuzzyDesignExperiments.m"")\n");
fprintf("  run(""experiments/fuzzy_rule_base/runAllRuleBaseExperiments.m"")\n\n");
end
