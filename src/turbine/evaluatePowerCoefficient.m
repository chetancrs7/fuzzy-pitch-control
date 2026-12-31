function [powerCoefficient, torqueCoefficient, isWithinTable] = ...
    evaluatePowerCoefficient(rotorPerformance, tipSpeedRatio, pitchAngle)
%EVALUATEPOWERCOEFFICIENT Look up how much wind power the rotor captures.
%   [CP, CQ, ISWITHINTABLE] = EVALUATEPOWERCOEFFICIENT(ROTORPERFORMANCE,
%   TIPSPEEDRATIO, PITCHANGLE) interpolates the power coefficient table.
%
%   Inputs:
%     rotorPerformance - Structure from getTurbineParameters.
%     tipSpeedRatio    - Tip-speed ratio (-), zero or more.
%     pitchAngle       - Blade pitch angle (rad).
%
%   Outputs:
%     powerCoefficient  - Cp (-). A negative value means that the rotor
%                         would give energy to the wind and slow down.
%     torqueCoefficient - Cq = Cp / TIPSPEEDRATIO (-).
%     isWithinTable     - False where TIPSPEEDRATIO is outside the table.
%
%   Outside the tip-speed ratios of the table there are no data, so the
%   results are only safe placeholders:
%     - Below the table, Cq keeps its value at the edge. Cp then falls to zero
%       with rotor speed, and torque needs no division by a speed near zero.
%     - Above the table, Cp keeps its value at the edge.
%   A pitch angle outside the table is an error.
%
%   To use other aerodynamic data, replace this function or the table file.

arguments
    rotorPerformance (1,1) struct
    tipSpeedRatio double {mustBeFinite, mustBeNonnegative}
    pitchAngle double {mustBeFinite}
end

angleTolerance = 1e-9; % rad, accepts rounding errors from unit conversion
if any(pitchAngle < rotorPerformance.minPitchAngle - angleTolerance | ...
        pitchAngle > rotorPerformance.maxPitchAngle + angleTolerance, "all")
    error("fuzzyPitch:evaluatePowerCoefficient:pitchOutOfRange", ...
        "The pitch angle must be between %.1f and %.1f degrees, the range of the table.", ...
        rad2deg(rotorPerformance.minPitchAngle), rad2deg(rotorPerformance.maxPitchAngle));
end

% The interpolant needs inputs of equal size.
[tipSpeedRatio, pitchAngle] = expandScalars(tipSpeedRatio, pitchAngle);

isWithinTable = tipSpeedRatio >= rotorPerformance.minTipSpeedRatio & ...
    tipSpeedRatio <= rotorPerformance.maxTipSpeedRatio;
tableTipSpeedRatio = min(max(tipSpeedRatio, rotorPerformance.minTipSpeedRatio), ...
    rotorPerformance.maxTipSpeedRatio);

% Column vectors stop the interpolant from guessing the layout of the inputs.
tablePowerCoefficient = reshape(rotorPerformance.interpolant( ...
    tableTipSpeedRatio(:), pitchAngle(:)), size(tipSpeedRatio));

torqueCoefficient = tablePowerCoefficient ./ ...
    max(tipSpeedRatio, rotorPerformance.minTipSpeedRatio);
powerCoefficient = torqueCoefficient .* tipSpeedRatio;
end

function [first, second] = expandScalars(first, second)
%EXPANDSCALARS Repeat a scalar so that both arrays have the same size.
if isscalar(first)
    first = repmat(first, size(second));
elseif isscalar(second)
    second = repmat(second, size(first));
end
end
