function test_bids_importchanlocs
    disp(which('bids_importchanlocs'));
    folder = tempname;
    mkdir(folder);
    cleanup = onCleanup(@() rmdir(folder, 's'));
    channelFile = fullfile(folder, 'control_channels.tsv');
    elecFile    = fullfile(folder, 'absent_electrodes.tsv');
    header      = 'name\ttype\tunits\treference\tstatus\n';
    existing    = struct('labels', {'C3' 'C4'}, 'ref', {'Fz' 'Fz'});

    % 1, the issue
    checkImport(channelFile, elecFile, [header 'C3\tEEG\tuV\tCz\tgood\nC4\tEEG\tuV\tCz\tbad\n'], [], ...
        {'Cz' 'Cz'}, {'good' 'bad'});
    % 2, crossed references
    checkImport(channelFile, elecFile, [header 'C1\tEEG\tuV\tC2\tgood\nC2\tEEG\tuV\tC1\tgood\n'], [], ...
        {'C2' 'C1'}, {'good' 'good'});
    % 3, reference column after status
    checkImport(channelFile, elecFile, ['name\ttype\tunits\tstatus\treference\n' ...
        'C3\tEEG\tuV\tgood\tCz\nC4\tEEG\tuV\tbad\tCz\n'], [], {'Cz' 'Cz'}, {'good' 'bad'});
    % 4, n/a keeps the existing reference
    checkImport(channelFile, elecFile, [header 'C3\tEEG\tuV\tn/a\tgood\nC4\tEEG\tuV\tCz\tbad\n'], existing, ...
        {'Fz' 'Cz'}, {'good' 'bad'});
    % 5, a blank cell keeps the existing reference
    checkImport(channelFile, elecFile, [header 'C3\tEEG\tuV\t\tgood\nC4\tEEG\tuV\tCz\tbad\n'], existing, ...
        {'Fz' 'Cz'}, {'good' 'bad'});
    % 6, all n/a keeps the existing references
    checkImport(channelFile, elecFile, [header 'C3\tEEG\tuV\tn/a\tgood\nC4\tEEG\tuV\tn/a\tbad\n'], existing, ...
        {'Fz' 'Fz'}, {'good' 'bad'});
    % 7, all n/a and nothing before
    checkImport(channelFile, elecFile, [header 'C3\tEEG\tuV\tn/a\tgood\nC4\tEEG\tuV\tn/a\tbad\n'], [], ...
        {'' ''}, {'good' 'bad'});
    % 8, no reference column
    checkImport(channelFile, elecFile, ['name\ttype\tunits\tstatus\n' ...
        'C3\tEEG\tuV\tgood\nC4\tEEG\tuV\tbad\n'], existing, {'Fz' 'Fz'}, {'good' 'bad'});
    disp('test_bids_importchanlocs: 8 cases passed');
end

function checkImport(channelFile, elecFile, contents, chanlocs, expectedRef, expectedStatus)
    fid = fopen(channelFile, 'wt');
    fprintf(fid, contents);
    fclose(fid);
    A = eeg_emptyset;
    A.nbchan = 2;
    if ~isempty(chanlocs)
        A.chanlocs = chanlocs;
    end
    B = bids_importchanlocs(A, channelFile, elecFile);
    ref = {B.chanlocs.ref};
    ref(cellfun(@isempty, ref)) = {''};
    assert(isequal(ref, expectedRef), 'Expected references %s, got %s', ...
        strjoin(expectedRef, ', '), strjoin(cellfun(@char, ref, 'UniformOutput', false), ', '));
    assert(isequal({B.chanlocs.status}, expectedStatus), 'Expected statuses %s, got %s', ...
        strjoin(expectedStatus, ', '), strjoin({B.chanlocs.status}, ', '));
end
