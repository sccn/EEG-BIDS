function test_pop_eventinfo_units
    samplePath = fullfile(fileparts(which('eeglab')), 'sample_data');
    EEG = pop_loadset('filename', 'eeglab_data.set', 'filepath', samplePath);
    EEG = pop_eventinfo(EEG, [], 'default');
    desc = EEG.BIDS.eInfoDesc;
    assert(isequal({desc.onset.Units, desc.duration.Units, desc.response_time.Units}, {'s','s','s'}));
    again = pop_eventinfo(EEG, [], 'default');
    assert(isequal(again.BIDS.eInfoDesc, desc));

    EEG.BIDS.eInfoDesc.onset.Units = 'second';
    legacy = {'millisecond','seconds','kilogram','years','ms','microvolts','dekameter','amperes','gram','Second'};
    expected = {'ms','s','kg','years','ms','uV','dam','A','g','Second'};
    for k = 1:numel(legacy)
        field = sprintf('delay%d', k);
        EEG.BIDS.eInfo(end+1,:) = {field, 'type'};
        EEG.BIDS.eInfoDesc.(field).Units = legacy{k};
    end
    converted = pop_eventinfo(EEG, [], 'default');
    assert(strcmp(converted.BIDS.eInfoDesc.onset.Units, 's'));
    assert(isequal(converted.BIDS.eInfo, EEG.BIDS.eInfo));
    for k = 1:numel(legacy)
        assert(strcmp(converted.BIDS.eInfoDesc.(sprintf('delay%d', k)).Units, expected{k}));
    end

    names = {'ampere','becquerel','candela','coulomb','degree Celsius','farad','gray','henry','hertz','joule','katal','kelvin','kilogram','lumen','lux','metre','mole','newton','ohm','pascal','radian','second','siemens','sievert','steradian','tesla','volt','watt','weber'};
    symbols = {'A','Bq','cd','C','oC','F','Gy','H','Hz','J','kat','K','kg','lm','lx','m','mol','N','Ohm','Pa','rad','s','S','Sv','sr','T','V','W','Wb'};
    prefixes = {'','deci','centi','milli','micro','nano','pico','femto','atto','zepto','yocto','deca','hecto','kilo','mega','giga','tera','peta','exa','zetta','yotta'};
    short = {'','d','c','m','u','n','p','f','a','z','y','da','h','k','M','G','T','P','E','Z','Y'};
    allUnits = EEG;
    for i = 1:numel(prefixes)
        for j = 1:numel(names)
            field = sprintf('unit%d_%d', i, j);
            allUnits.BIDS.eInfo(end+1,:) = {field, 'type'};
            allUnits.BIDS.eInfoDesc.(field).Units = [prefixes{i} names{j}];
        end
    end
    allUnits = pop_eventinfo(allUnits, [], 'default');
    for i = 1:numel(prefixes)
        for j = 1:numel(names)
            field = sprintf('unit%d_%d', i, j);
            assert(strcmp(allUnits.BIDS.eInfoDesc.(field).Units, [short{i} symbols{j}]), field);
        end
    end

    EEG.BIDS.eInfoDesc.onset.Units = 's';
    EEG.BIDS.eInfoDesc.delay1.Units = 'ms';
    EEG.BIDS.eInfoDesc.delay2.Units = 'uV';
    EEG.BIDS.eInfoDesc.delay3.Units = 'cd';
    EEG.BIDS.eInfoDesc.delay4.Units = 'kg';
    EEG.BIDS.eInfoDesc.delay5.Units = 'years';
    failure = [];
    t = timer('StartDelay', 2, 'TimerFcn', @editTable);
    cleanup = onCleanup(@() delete(t));
    start(t);
    edited = pop_eventinfo(EEG);
    if ~isempty(failure)
        rethrow(failure);
    end
    assert(strcmp(edited.BIDS.eInfoDesc.onset.Units, 'ms'));
    assert(strcmp(edited.BIDS.eInfoDesc.delay1.Units, 's'));
    assert(strcmp(edited.BIDS.eInfoDesc.delay2.Units, 'uV'));
    disp('test_pop_eventinfo_units: defaults, legacy units, 609 combinations and window passed');

    function editTable(~, ~)
        try
            tbl = findobj('Tag', 'eventBidsTable');
            rows = {'onset','delay1','delay2','delay3','delay4','delay5'};
            [found, idx] = ismember(rows, tbl.Data(:,1));
            assert(all(found));
            assert(isequal(tbl.Data(idx,6)', {'second','second','volt','candela','kilogram','years'}));
            assert(isequal(tbl.Data(idx,7)', {[],'milli','micro',[],[],[]}));
            edits = {'milli',' '};
            for n = 1:2
                evt = struct('Source', tbl, 'Indices', [idx(n) 7], ...
                    'EditData', edits{n}, 'PreviousData', tbl.Data{idx(n),7});
                tbl.Data{idx(n),7} = edits{n};
                feval(tbl.CellEditCallback, tbl, evt);
            end
            ok = findobj(ancestor(tbl, 'figure'), 'String', 'Ok');
            feval(ok.Callback, ok, []);
        catch err
            failure = err;
            delete(findobj('Type', 'figure', 'Name', 'Edit BIDS event info - pop_eventinfo'));
        end
    end
end
