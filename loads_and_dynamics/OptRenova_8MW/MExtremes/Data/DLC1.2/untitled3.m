
clc;
clear;
close all;

%% 1. Select folder
folderPath = uigetdir(pwd,'Select OpenFAST OUT Files');

if folderPath == 0
    return;
end

files = dir(fullfile(folderPath,'*.out'));

if isempty(files)
    error('No .out files found!');
end

%% 2. Settings
ignoreInitialTime = 100;
minWindSpeed = 0.5;
velocityStep = 0.5;

AllVelocity = [];
AllPower = [];
AllTime = [];
FileNumber = [];

%% 3. Read all simulation files
for k = 1:length(files)

    filePath = fullfile(folderPath,files(k).name);

    fprintf('Reading: %s\n',files(k).name);

    fid = fopen(filePath,'r');

    if fid == -1
        warning('Cannot open: %s',files(k).name);
        continue;
    end

    header = cell(8,1);

    for j = 1:8
        header{j} = fgetl(fid);
    end

    fclose(fid);

    channelNames = strsplit(strtrim(header{7}));

    velocityIndex = find(strcmp(channelNames,'Wind1VelX'),1);
    powerIndex = find(strcmp(channelNames,'GenPwr'),1);

    if isempty(velocityIndex) || isempty(powerIndex)
        warning('Channels missing: %s',files(k).name);
        continue;
    end

    data = readmatrix(filePath,...
        'FileType','text',...
        'NumHeaderLines',8);

    if isempty(data) || size(data,2) < max(velocityIndex,powerIndex)
        continue;
    end

    time = data(:,1);
    velocity = data(:,velocityIndex);
    power = data(:,powerIndex);

    valid = time >= ignoreInitialTime & ...
            velocity >= minWindSpeed & ...
            isfinite(velocity) & ...
            isfinite(power);

    time = time(valid);
    velocity = velocity(valid);
    power = power(valid);

    if isempty(velocity)
        continue;
    end

    AllVelocity = [AllVelocity;velocity];
    AllPower = [AllPower;power];
    AllTime = [AllTime;time];

    FileNumber = [FileNumber;repmat(k,length(velocity),1)];

end

%% 4. Check data
if isempty(AllVelocity)
    error('No valid data found!');
end

%% 5. Sort raw data
[AllVelocity,sortIndex] = sort(AllVelocity);

AllPower = AllPower(sortIndex);
AllTime = AllTime(sortIndex);
FileNumber = FileNumber(sortIndex);

%% 6. Calculate average power curve
% Group raw points by wind speed bins

velocityBins = round(AllVelocity/velocityStep)*velocityStep;

uniqueWind = unique(velocityBins);

AverageWind = zeros(length(uniqueWind),1);
AveragePower = zeros(length(uniqueWind),1);

for k = 1:length(uniqueWind)

    idx = velocityBins == uniqueWind(k);

    AverageWind(k) = mean(AllVelocity(idx));
    AveragePower(k) = mean(AllPower(idx));

end

% Sort average curve
[AverageWind,idx] = sort(AverageWind);
AveragePower = AveragePower(idx);

%% 7. MATLAB Plot
figure('Color','w','Position',[100 100 1100 650]);

scatter(AllVelocity,AllPower,8,...
    'MarkerFaceColor',[0.35 0.65 0.85],...
    'MarkerEdgeColor','none',...
    'MarkerFaceAlpha',0.15);

hold on;

plot(AverageWind,AveragePower,'-o',...
    'Color',[0.90 0.12 0.12],...
    'LineWidth',3,...
    'MarkerSize',8,...
    'MarkerFaceColor',[0.90 0.12 0.12]);

grid on;
box on;

xlabel('Wind Velocity X (m/s)');
ylabel('Generator Power (kW)');

title('OPTIMUS 8 MW - Power Curve');

legend('All Raw Simulation Points',...
       'Average Power Curve',...
       'Location','best');

set(gca,'FontSize',13,'LineWidth',1.2);

hold off;

%% 8. Prepare Excel tables

RawTable = table(...
    FileNumber,...
    AllTime,...
    AllVelocity,...
    AllPower,...
    'VariableNames',...
    {'SimulationNumber','Time_s',...
     'Wind1VelX_ms','GenPwr_kW'});

AverageTable = table(...
    AverageWind,...
    AveragePower,...
    'VariableNames',...
    {'WindVelocity_ms','AverageGenPwr_kW'});

%% 9. Export Excel
excelFile = fullfile(folderPath,...
    'OPTIMUS_All_Power_Curve.xlsx');

writetable(RawTable,excelFile,...
    'Sheet','All Raw Points');

writetable(AverageTable,excelFile,...
    'Sheet','Average Curve');

%% 10. Excel Formatting and Chart
try

    Excel = actxserver('Excel.Application');
    Excel.Visible = false;
    Excel.DisplayAlerts = false;

    Workbook = Excel.Workbooks.Open(excelFile);

    RawSheet = Workbook.Sheets.Item('All Raw Points');
    AvgSheet = Workbook.Sheets.Item('Average Curve');

    % Colors
    darkBlue = 8404992;
    white = 16777215;
    red = 2360217;
    lightBlue = 15132390;

    %% Format Raw Data Sheet
    RawSheet.Rows.Item(1).Font.Bold = true;
    RawSheet.Rows.Item(1).Font.Color = white;
    RawSheet.Rows.Item(1).Interior.Color = darkBlue;
    RawSheet.Rows.Item(1).RowHeight = 28;
    RawSheet.Columns.AutoFit;

    %% Format Average Sheet
    AvgSheet.Rows.Item(1).Font.Bold = true;
    AvgSheet.Rows.Item(1).Font.Color = white;
    AvgSheet.Rows.Item(1).Interior.Color = darkBlue;
    AvgSheet.Rows.Item(1).RowHeight = 28;
    AvgSheet.Columns.AutoFit;

    %% Create Power Curve Sheet
    ChartSheet = Workbook.Sheets.Add([],AvgSheet);
    ChartSheet.Name = 'Power Curve';

    %% Create chart
    lastRaw = height(RawTable)+1;
    lastAvg = height(AverageTable)+1;

    ChartObj = ChartSheet.ChartObjects.Add(30,30,950,580);
    Chart = ChartObj.Chart;

    Chart.ChartType = 75;

    %% Series 1: Raw Points
    RawSeries = Chart.SeriesCollection.NewSeries;

    RawSeries.Name = 'Raw Simulation Data';
    RawSeries.XValues = RawSheet.Range(...
        ['C2:C',num2str(lastRaw)]);
    RawSeries.Values = RawSheet.Range(...
        ['D2:D',num2str(lastRaw)]);

    RawSeries.ChartType = 75;
    RawSeries.MarkerStyle = 8;
    RawSeries.MarkerSize = 3;
    RawSeries.Format.Line.Visible = 0;

    RawSeries.MarkerForegroundColor = lightBlue;
    RawSeries.MarkerBackgroundColor = lightBlue;

    %% Series 2: Average Curve
    AvgSeries = Chart.SeriesCollection.NewSeries;

    AvgSeries.Name = 'Average Power Curve';
    AvgSeries.XValues = AvgSheet.Range(...
        ['A2:A',num2str(lastAvg)]);
    AvgSeries.Values = AvgSheet.Range(...
        ['B2:B',num2str(lastAvg)]);

    AvgSeries.ChartType = 74;
    AvgSeries.MarkerStyle = 8;
    AvgSeries.MarkerSize = 9;

    AvgSeries.Format.Line.ForeColor.RGB = red;
    AvgSeries.Format.Line.Weight = 3;

    AvgSeries.MarkerForegroundColor = red;
    AvgSeries.MarkerBackgroundColor = red;

    %% Chart Design
    Chart.HasTitle = true;
    Chart.ChartTitle.Text = ...
        'OPTIMUS 8 MW - Average Power Curve';

    Chart.HasLegend = true;
    Chart.Legend.Position = -4107;

    Chart.Axes(1).HasTitle = true;
    Chart.Axes(1).AxisTitle.Text = ...
        'Wind Velocity (m/s)';

    Chart.Axes(2).HasTitle = true;
    Chart.Axes(2).AxisTitle.Text = ...
        'Generator Power (kW)';

    Chart.ChartArea.Format.Fill.ForeColor.RGB = white;
    Chart.PlotArea.Format.Fill.ForeColor.RGB = white;

    Chart.Axes(1).HasMajorGridlines = true;
    Chart.Axes(2).HasMajorGridlines = true;

    %% Save
    Workbook.Save;
    Workbook.Close;

    Excel.Quit;
    delete(Excel);

catch ME

    warning('Excel chart error: %s',ME.message);

    try
        Workbook.Close(false);
        Excel.Quit;
        delete(Excel);
    catch
    end

end

%% 11. Final message
fprintf('\n================================\n');
fprintf('Power Curve Export Completed!\n');
fprintf('Raw points: %d\n',length(AllVelocity));
fprintf('Average points: %d\n',length(AverageWind));
fprintf('File: %s\n',excelFile);
fprintf('================================\n');
