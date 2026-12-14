function output=nhpulseServicePhoneScan(context,inputs,config)
% NHPULSESERVICEPHONESCAN Manifest-backed scan preparation, alignment and warp.
% config.action: crop, fiducials, register, object, warp. inputs are registered
% artifact references, never base-workspace variables. All outputs are run-local.
    nhpulseServiceInternal('validateContext',context);
    action=validatestring(config.action,{'crop','fiducials','register','object','warp','keepout'});
    args=nhpulseServiceInternal('options',get(config,'engineOptions',struct()));
    quiet={'force',get(config,'force',true),'showFigures',get(config,'showFigures',true), ...
        'saveFigures',get(config,'saveFigures',true),'verbose',get(config,'verbose',true)};
    parents={}; roles={};
    switch action
        case 'crop'
            scan=resolve('scan','nhpulse.phoneScan');
            file=path('phoneHead.mat');
            result=acsCropPhoneScanToHead(scan.path,args{:},quiet{:},'outputFile',file, ...
                'outputPlyFile',path('phoneHead.ply'),'interactive',get(config,'interactive',true));
            if isfield(result,'accepted') && ~result.accepted
                error('nhpulseServicePhoneScan:Cancelled','Phone scan cropping cancelled.');
            end
            key='phone-head'; type='nhpulse.phoneScan';
        case 'fiducials'
            scan=resolve('scan','nhpulse.phoneScan'); file=path('phoneFiducials.mat');
            result=acsSelectPhoneScanFiducials(scan.path,args{:},quiet{:}, ...
                'outputFile',file,'fiducialLabels',get(config,'fiducialLabels',{'Nas','Lpa','Rpa','Loc','Roc','Ini'}), ...
                'editMode',get(config,'editMode','always'));
            key='phone-fiducials'; type='nhpulse.fiducials';
        case 'register'
            scan=resolve('scan','nhpulse.phoneScan'); scalp=resolve('scalp','nhpulse.scalpModel');
            model=resolve('modelFiducials','nhpulse.fiducials'); phone=resolve('phoneFiducials','nhpulse.fiducials');
            file=path('phoneRegistration.mat');
            result=acsRegisterPhoneScanToCapMakerFrame(scan.path,scalp.path,args{:},quiet{:}, ...
                'outputFile',file,'modelFiducialsFile',model.path,'phoneFiducialsFile',phone.path, ...
                'fiducialLabels','auto','targetFrame','preCrop','useHeadpostTarget',false, ...
                'initializationMode','fiducial','transformType','rigid', ...
                'icpIterations',get(config,'icpIterations',0));
            key='phone-registration'; type='nhpulse.registration';
        case 'object'
            registration=resolve('registration','nhpulse.registration'); file=path('phoneObject.mat');
            result=acsSelectPhoneScanObject(registration.path,args{:},quiet{:},'outputFile',file, ...
                'objectName','headpost','editMode',get(config,'editMode','always'));
            key='phone-object'; type='nhpulse.implantTrace';
        case 'keepout'
            object=resolve('object','nhpulse.implantTrace'); scalp=resolve('scalp','nhpulse.scalpModel');
            source=resolve('referenceScalp','nhpulse.scalpModel'); file=path('phoneHeadpostKeepout.mat');
            result=acsMakeImplantExclusionFromPhoneObject(object.path,scalp.path,args{:},quiet{:}, ...
                'sourceSkinCacheFile',source.path,'outputFile',file,'objectName','headpost');
            key='phone-headpost-keepout'; type='nhpulse.exclusion';
        case 'warp'
            scalp=resolve('scalp','nhpulse.scalpModel'); registration=resolve('registration','nhpulse.registration');
            objectFile='';
            if get(config,'excludePhoneObject',true) && isfield(inputs,'object') && ~isempty(inputs.object)
                object=resolve('object','nhpulse.implantTrace'); objectFile=object.path;
            end
            file=path('warpedScalp.mat');
            defaults=struct('maxTraceDistanceMm',75,'maxInflationMm',45, ...
                'influenceRadiusMm',90,'influenceSigmaMm',45,'smoothingIterations',80, ...
                'smoothingBlend',0.55,'seedWeight',0.45,'robustUpperPercentile',99.9, ...
                'surfaceSmoothingIterations',8,'dentRepairMode','auto', ...
                'dentRepairIterations',5,'dentRepairMinDentMm',1, ...
                'dentRepairMaxMoveMm',12,'dentRepairMaxFlaggedFraction',0.08);
            defaults.influenceRadiusMm=get(config,'influenceRadiusMm',90);
            defaults.influenceSigmaMm=defaults.influenceRadiusMm/2;
            defaults.maxInflationMm=get(config,'maxInflationMm',45);
            defaults.surfaceSmoothingIterations=get(config,'surfaceSmoothingIterations',8);
            defaults.dentRepairMode=get(config,'dentRepairMode','auto');
            defaults=nhpulseServiceInternal('options',defaults);
            result=acsWarpScalpSurfaceToPhoneScan(scalp.path,registration.path,defaults{:},args{:},quiet{:}, ...
                'outputFile',file,'phoneObjectExclusionFile',objectFile, ...
                'excludePhoneObjectPoints',~isempty(objectFile),'excludeHeadpostPoints',false, ...
                'displacementScale',get(config,'displacementScale',1), ...
                'makeRoastMask',false,'makeRoastT1Copy',false);
            key='warped-scalp'; type='nhpulse.scalpModel';
    end
    result=acsDataOnlyReport(result);
    [record,handle]=nhpulseServiceInternal('record',context,key,type,file, ...
        'label',key,'parentKeys',parents,'parentRoles',roles);
    output=nhpulseServiceInternal('result',['phoneScan-' action],context,result, ...
        struct('product',handle,'records',record),config);
    function h=resolve(name,typeName)
        if ~isfield(inputs,name)||isempty(inputs.(name)), error('nhpulseServicePhoneScan:MissingInput','inputs.%s is required.',name); end
        h=nhpulseServiceInternal('resolve',context,inputs.(name),'expectedType',typeName);
        parents{end+1}=h.artifactKey; roles{end+1}=name;
    end
    function file=path(name), file=nhpulseServiceInternal('outputPath',context,'phone',name); end
end
function value=get(S,key,fallback), value=nhpulseServiceInternal('field',S,key,fallback); end
