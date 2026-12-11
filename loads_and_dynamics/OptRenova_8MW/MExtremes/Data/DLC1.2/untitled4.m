
%% 7. Create Upward Average Power Curve

% Sort average points by wind velocity
[AverageWind,idx] = sort(AverageWind);
AveragePower = AveragePower(idx);
StdPower = StdPower(idx);

% Keep original average values
OriginalAveragePower = AveragePower;

% Make average curve monotonically increasing
UpwardAveragePower = cummax(OriginalAveragePower);

% Plot raw data and average curve
figure('Color','w','Position',[100 100 1100 650]);

scatter(AllVelocity,AllPower,8,...
    'MarkerFaceColor',[0.35 0.65 0.85],...
    'MarkerEdgeColor','none',...
    'MarkerFaceAlpha',0.15);

hold on;

% Original average
scatter(AverageWind,OriginalAveragePower,45,...
    'MarkerFaceColor',[0.20 0.55 0.30],...
    'MarkerEdgeColor','none');

% Corrected upward average curve
plot(AverageWind,UpwardAveragePower,...
    '-o',...
    'Color',[0.90 0.25 0.12],...
    'LineWidth',2.8,...
    'MarkerSize',7,...
    'MarkerFaceColor',[0.90 0.25 0.12]);

grid on;
box on;

xlabel('Wind Velocity (m/s)');
ylabel('Generator Power (kW)');

title('OPTIMUS 8 MW - Upward Average Power Curve');

legend('Raw Simulation Data',...
       'Original Average',...
       'Monotonic Average Power Curve',...
       'Location','best');

set(gca,'FontSize',13,'LineWidth',1.2);

hold off;
