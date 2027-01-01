function dampingRatio = calculateLoopDamping(linear, config, actuator)
%CALCULATELOOPDAMPING How well swings of the PID-controlled rotor die out.
%   DAMPINGRATIO = CALCULATELOOPDAMPING(LINEAR, CONFIG, ACTUATOR) returns the
%   damping ratio of the least damped motion in the closed loop, for each wind
%   speed in LINEAR:
%
%     1 or more - settles without swinging
%     0.4       - each swing has about 6 % of the size of the one before
%     0         - swings forever
%     below 0   - swings grow, so the loop is unstable
%
%   Inputs:
%     linear   - Structure from linearizeTurbine.
%     config   - Structure from pidConfig.
%     actuator - Structure from getPitchActuatorParameters. Its time constant
%                must be above zero.
%
%   The calculation includes the lag of the actuator, the derivative filter and
%   the fixed time between updates. It is valid for small deviations only,
%   because it ignores every limit.

arguments
    linear (1,1) struct
    config (1,1) struct
    actuator (1,1) struct
end

dampingRatio = zeros(size(linear.windSpeed));
for index = 1:numel(dampingRatio)
    step = describeOneStep(linear.selfCorrection(index), linear.pitchEffect(index), ...
        config, actuator.timeConstant, config.sampleTime);
    rates = log(eig(step)) / config.sampleTime;
    rates = rates(abs(rates) > 1e-6); % an integral that is switched off never moves
    dampingRatio(index) = min(-real(rates) ./ abs(rates));
end
end

function step = describeOneStep(selfCorrection, pitchEffect, config, timeConstant, timeStep)
%DESCRIBEONESTEP Matrix that turns the state of one update into the next.
%   The state contains the speed error (rad/s), pitch deviation (rad), pitch
%   rate (rad/s), integral contribution (deg/s), previous speed error (rad/s) and
%   filtered error rate (rad/s^2).

% Rotor and actuator while the command is held, solved exactly.
motion = [-selfCorrection, -pitchEffect, 0, 0; ...
    0, 0, 1, 0; ...
    0, 0, -1 / timeConstant, deg2rad(1) / timeConstant; ...
    0, 0, 0, 0];
solution = expm(motion * timeStep);
plant = solution(1:3, 1:3);
effectOfCommand = solution(1:3, 4);

% The same equations as in updatePidController, without the limits.
newShare = 1 - exp(-timeStep / config.derivativeFilterTime);
filterRow = [newShare / timeStep, 0, 0, 0, -newShare / timeStep, 1 - newShare];
integralRow = [config.gains.integral * timeStep, 0, 0, 1, 0, 0];
commandRow = [config.gains.proportional, 0, 0, 0, 0, 0] + integralRow + ...
    config.gains.derivative * filterRow;

step = [plant, zeros(3); zeros(3, 6)];
step(1:3, :) = step(1:3, :) + effectOfCommand * commandRow;
step(4, :) = integralRow;
step(5, 1) = 1;
step(6, :) = filterRow;
end
