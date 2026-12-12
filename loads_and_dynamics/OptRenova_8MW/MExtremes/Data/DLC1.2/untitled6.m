
clc;
clear;
close all;

%% 1. Select OpenFAST Results Folder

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
AllFileNames = strings(0,1);

SimulationResults = [];
SimulationNames = strings(0,1);

%% 3. Read All Simulation Files

for k = 1:length(files)

    filePath = fullfile(folderPath,files(k).name);

    fprintf('Processing: %s\n',files(k).name);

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
        warning('Required channels missing: %s',files(k).name);
        continue;
    end

    %% Read Numerical Data

    data = readmatrix(filePath,...
        'FileType','text',...
        'NumHeaderLines',8);

    if isempty(data) || size(data,2) < max(velocityIndex,powerIndex)
        warning('Invalid data: %s',files(k).name);
        continue;
    end

    time = data(:,1);
    velocity = data(:,velocityIndex);
    power = data(:,powerIndex);

    %% Filter Data

    valid = time >= ignoreInitialTime & ...
            velocity >= minWindSpeed & ...
            isfinite(velocity) & ...
            isfinite(power);

    time = time(valid);
    velocity = velocity(valid);
    power = power(valid);

    if isempty(velocity)
        warning('No valid data: %s',files(k).name);
        continue;
    end

    %% Store All Raw Data

    AllVelocity = [AllVelocity;velocity];
    AllPower = [AllPower;power];
    AllTime = [AllTime;time];

    AllFileNames = [AllFileNames;
        repmat(string(files(k).name),length(velocity),1)];

    %% Calculate Average for Each Simulation

    avgVelocity = mean(velocity);
    avgPower = mean(power);

    SimulationResults = [SimulationResults;
        avgVelocity,avgPower];

    SimulationNames = [SimulationNames;
        string(files(k).name)];

end

%% 4. Check Results

if isempty(SimulationResults)
    error('No valid simulation results found.');
end

%% 5. Group Simulations by Wind Speed

windBins = round(SimulationResults(:,1)/velocityStep)*velocityStep;

uniqueWind = unique(windBins);

AverageWind = zeros(length(uniqueWind),1);
AveragePower = zeros(length(uniqueWind),1);
StdPower = zeros(length(uniqueWind),1);

for k = 1:length(uniqueWind)

    idx = windBins == uniqueWind(k);

    AverageWind(k) = mean(SimulationResults(idx,1));
    AveragePower(k) = mean(SimulationResults(idx,2));
    StdPower(k) = std(SimulationResults(idx,2));

end

%% 6. Sort Average Curve

[AverageWind,idx] = sort(AverageWind);

AveragePower = AveragePower(idx);
StdPower = StdPower(idx);

%% 7. Sort Raw Data

[AllVelocity,sortIndex] = sort(AllVelocity);

AllPower = AllPower(sortIndex);
AllTime = AllTime(sortIndex);
AllFileNames = AllFileNames(sortIndex);

%% 8. MATLAB Combined Plot

figure('Color','w','Position',[100 100 1200 700]);

% Raw Data
scatter(AllVelocity,AllPower,5,...
    'MarkerFaceColor',[0.80 0.80 0.80],...
    'MarkerEdgeColor','none',...
    'MarkerFaceAlpha',0.18);

hold on;

% Average Power Curve
plot(AverageWind,AveragePower,'-o',...
    'Color',[1.00 0.10 0.05],...
    'LineWidth',4,...
    'MarkerSize',10,...
    'MarkerFaceColor',[1.00 0.10 0.05]);

grid on;
box on;

xlabel('Wind Velocity X (m/s)');
ylabel('Generator Power (kW)');

title('OPTIMUS 8 MW - Power Curve');

legend('Raw Simulation Data',...
       'Average Power Curve',...
       'Location','best');

xlim([0 40]);
ylim([0 10000]);

set(gca,'FontSize',13,'LineWidth',1.2);

hold off;

%% 9. Prepare Excel Tables

RawTable = table(...
    AllFileNames,...
    AllTime,...
    AllVelocity,...
    AllPower,...
    'VariableNames',...
    {'Simulation','Time_s',...
     'Wind1VelX_ms','GenPwr_kW'});

AverageTable = table(...
    AverageWind,...
    AveragePower,...
    StdPower,...
    'VariableNames',...
    {'WindVelocity_ms','AverageGenPwr_kW','StdGenPwr_kW'});

SimulationTable = table(...
    SimulationNames,...
    SimulationResults(:,1),...
    SimulationResults(:,2),...
    'VariableNames',...
    {'Simulation','AverageWind_ms','AveragePower_kW'});

%% 10. Export Excel

excelFile = fullfile(folderPath,...
    'OPTIMUS_8MW_Power_Curve.xlsx');

writetable(RawTable,excelFile,...
    'Sheet','Raw Data');

writetable(AverageTable,excelFile,...
    'Sheet','Average Power Curve');

writetable(SimulationTable,excelFile,...
    'Sheet','Individual Simulations');

%% 11. Excel Formatting and Chart

try

    Excel = actxserver('Excel.Application');

    Excel.Visible = false;
    Excel.DisplayAlerts = false;

    Workbook = Excel.Workbooks.Open(excelFile);

    RawSheet = Workbook.Sheets.Item('Raw Data');
    AvgSheet = Workbook.Sheets.Item('Average Power Curve');
    SimSheet = Workbook.Sheets.Item('Individual Simulations');

    %% Professional Colors

    darkBlue = 8404992;
    white = 16777215;

    % Excel RGB function
    excelRGB = @(r,g,b) r + 256*g + 65536*b;

    rawColor = excelRGB(220,220,220);
    redColor = excelRGB(255,0,0);
    darkRed = excelRGB(180,0,0);

    %% Format Worksheets

    Sheets = {RawSheet,AvgSheet,SimSheet};

    for s = 1:3

        Sheet = Sheets{s};

        Sheet.Rows.Item(1).Font.Bold = true;
        Sheet.Rows.Item(1).Font.Color = white;
        Sheet.Rows.Item(1).Interior.Color = darkBlue;
        Sheet.Rows.Item(1).RowHeight = 28;

        Sheet.Columns.AutoFit;

    end

    %% Number Formatting

    RawSheet.Columns.Item(2).NumberFormat = '0.00';
    RawSheet.Columns.Item(3).NumberFormat = '0.00';
    RawSheet.Columns.Item(4).NumberFormat = '#,##0.00';

    AvgSheet.Columns.Item(1).NumberFormat = '0.00';
    AvgSheet.Columns.Item(2).NumberFormat = '#,##0.00';
    AvgSheet.Columns.Item(3).NumberFormat = '#,##0.00';

    SimSheet.Columns.Item(2).NumberFormat = '0.00';
    SimSheet.Columns.Item(3).NumberFormat = '#,##0.00';

    %% Create Chart Sheet

    ChartSheet = Workbook.Sheets.Add([],Workbook.Sheets.Item(3));
    ChartSheet.Name = 'Power Curve Chart';

    %% Last Rows

    lastRaw = height(RawTable)+1;
    lastAvg = height(AverageTable)+1;

    %% Create Chart

    ChartObj = ChartSheet.ChartObjects.Add(30,30,1100,650);

    Chart = ChartObj.Chart;

    Chart.ChartType = -4169;

    %% SERIES 1: RAW DATA POINTS

    RawSeries = Chart.SeriesCollection.NewSeries;

    RawSeries.Name = 'Raw Simulation Data';

    % X = Wind Velocity (Column C)
    RawSeries.XValues = RawSheet.Range(...
        ['C2:C',num2str(lastRaw)]);

    % Y = Generator Power (Column D)
    RawSeries.Values = RawSheet.Range(...
        ['D2:D',num2str(lastRaw)]);

    RawSeries.ChartType = -4169;

    RawSeries.MarkerStyle = 8;
    RawSeries.MarkerSize = 1;

    RawSeries.MarkerForegroundColor = rawColor;
    RawSeries.MarkerBackgroundColor = rawColor;

    RawSeries.Format.Line.Visible = 0;

    %% SERIES 2: AVERAGE POWER CURVE LINE

    AvgLine = Chart.SeriesCollection.NewSeries;

    AvgLine.Name = 'Average Power Curve';

    AvgLine.XValues = AvgSheet.Range(...
        ['A2:A',num2str(lastAvg)]);

    AvgLine.Values = AvgSheet.Range(...
        ['B2:B',num2str(lastAvg)]);

    AvgLine.ChartType = 74;

    % Red thick line
    AvgLine.MarkerStyle = -4142;

    AvgLine.Format.Line.Visible = -1;
    AvgLine.Format.Line.ForeColor.RGB = redColor;
    AvgLine.Format.Line.Weight = 5;

    %% SERIES 3: AVERAGE MARKERS

    AvgMarkers = Chart.SeriesCollection.NewSeries;

    AvgMarkers.Name = 'Average Curve Points';

    AvgMarkers.XValues = AvgSheet.Range(...
        ['A2:A',num2str(lastAvg)]);

    AvgMarkers.Values = AvgSheet.Range(...
        ['B2:B',num2str(lastAvg)]);

    AvgMarkers.ChartType = -4169;

    AvgMarkers.MarkerStyle = 8;
    AvgMarkers.MarkerSize = 10;

    AvgMarkers.MarkerForegroundColor = darkRed;
    AvgMarkers.MarkerBackgroundColor = redColor;

    AvgMarkers.Format.Line.Visible = 0;

    %% Chart Plot Order

    RawSeries.PlotOrder = 1;
    AvgLine.PlotOrder = 2;
    AvgMarkers.PlotOrder = 3;

    %% Chart Design

    Chart.HasTitle = true;
    Chart.ChartTitle.Text = 'OPTIMUS 8 MW - Power Curve';

    Chart.HasLegend = true;
    Chart.Legend.Position = -4107;

    Chart.Axes(1).HasTitle = true;
    Chart.Axes(1).AxisTitle.Text = 'Wind Velocity (m/s)';

    Chart.Axes(2).HasTitle = true;
    Chart.Axes(2).AxisTitle.Text = 'Generator Power (kW)';

    %% Axis Limits

    Chart.Axes(1).MinimumScale = 0;
    Chart.Axes(1).MaximumScale = 40;

    Chart.Axes(2).MinimumScale = 0;
    Chart.Axes(2).MaximumScale = 10000;

    Chart.Axes(1).HasMajorGridlines = true;
    Chart.Axes(2).HasMajorGridlines = true;

    %% Chart Background

    Chart.ChartArea.Format.Fill.ForeColor.RGB = white;
    Chart.PlotArea.Format.Fill.ForeColor.RGB = white;

    %% Save Workbook

    Workbook.Save;
    Workbook.Close;

    Excel.Quit;
    delete(Excel);

    fprintf('\nExcel Chart Created Successfully!\n');

catch ME

    warning('Excel error: %s',ME.message);

    try
        Workbook.Close(false);
        Excel.Quit;
        delete(Excel);
    catch
    end

end

%% 12. Final Results

fprintf('\n====================================\n');
fprintf('OPTIMUS 8 MW Power Curve Completed\n');
fprintf('Raw points: %d\n',length(AllVelocity));
fprintf('Individual simulations: %d\n',height(SimulationTable));
fprintf('Average points: %d\n',height(AverageTable));
fprintf('Excel file: %s\n',excelFile);
fprintf('====================================\n');
