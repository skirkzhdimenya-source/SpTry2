local s_CSM_SSO_CharacterFuncControll = _SP.MakeClass(_SP.CommonDefine.LuaFilePath.SubModuleSystemBase)
local SystemDisableSource = _SP.DataManager.DataEnumTypeConfig.SystemDisableSource
local SystemLogName = "s_CSM_SSO_CharacterFuncControll"
function s_CSM_SSO_CharacterFuncControll:OnConstruct()
  _SP.Logger.LogWithGFrameNumber("[%s] OnConstruct", SystemLogName)
  self.RulesByCharacterID = {}
  self.AppliedFunctionMap = {}
  self.CurrentCharacterID = nil
  self.CurrentCharacterBindID = nil
end
function s_CSM_SSO_CharacterFuncControll:OnInitialize()
  _SP.Logger.LogWithGFrameNumber("[%s] OnInitialize", SystemLogName)
  self.Observer = self.ParentSubModule:GetSubModuleSystem("Observer")
  if self.Observer then
    self:InitConfig()
    self.CurrentCharacterBindID = self.Observer:RegisterStateChangeDelegate(SystemDisableSource.CurrentCharacter, self, self.OnCurrentCharacterChanged)
    if self.CurrentCharacterBindID then
      local CurrentCharacterID = self.Observer:GetConditionState(SystemDisableSource.CurrentCharacter)
      if type(CurrentCharacterID) == "number" then
        self:ApplyCharacterRules(CurrentCharacterID)
      end
      return
    end
    _SP.Logger.LogError("s_CSM_SSO_CharacterFuncControll:OnInitialize register CurrentCharacter failed")
    return
  end
  _SP.Logger.LogError("s_CSM_SSO_CharacterFuncControll:OnInitialize Observer is nil")
end
function s_CSM_SSO_CharacterFuncControll:OnUnInitialize()
  _SP.Logger.LogWithGFrameNumber("[%s] OnUnInitialize", SystemLogName)
  if self.Observer then
    if self.CurrentCharacterBindID then
      self.Observer:UnRegisterStateChangeDelegate(SystemDisableSource.CurrentCharacter, self.CurrentCharacterBindID)
      self.CurrentCharacterBindID = nil
    end
  end
  self:ClearAppliedRules()
  self.Observer = nil
end
function s_CSM_SSO_CharacterFuncControll:InitConfig()
  self.RulesByCharacterID = {}
  local ConfigTable = _SP.DataManager:GetTable(_SP.DataManager.DBConfig.TableType.C_SystemDisableTable_Character)
  if ConfigTable then
    for _k0, Rule in pairs(ConfigTable) do
      if self:IsValidRule(Rule) then
        local CharacterRules = self.RulesByCharacterID[Rule.CharacterID]
        if not CharacterRules then
          CharacterRules = {}
          self.RulesByCharacterID[Rule.CharacterID] = CharacterRules
        end
        if CharacterRules[Rule.SystemFunctionType] then
          _SP.Logger.LogCfgError("C_SystemDisableTable_Character", Rule.ID, nil, "s_CSM_SSO_CharacterFuncControll:InitConfig duplicate CharacterID and SystemFunctionType")
        else
          CharacterRules[Rule.SystemFunctionType] = {
            ID = Rule.ID,
            CharacterID = Rule.CharacterID,
            SystemFunctionType = Rule.SystemFunctionType,
            DisableToast = Rule.DisableToast or 0,
          }
        end
      else
        _SP.Logger.LogCfgError("C_SystemDisableTable_Character", Rule and Rule.ID or nil, nil, "s_CSM_SSO_CharacterFuncControll:InitConfig invalid rule")
      end
    end
    return
  end
  _SP.Logger.LogCfgError("C_SystemDisableTable_Character", nil, nil, "s_CSM_SSO_CharacterFuncControll:InitConfig table not found")
end
function s_CSM_SSO_CharacterFuncControll:IsValidRule(Rule)
  if type(Rule) == "table" then
    if type(Rule.ID) == "number" then
      if Rule.ID <= 0 then
        return false
      end
      if type(Rule.CharacterID) == "number" then
        if Rule.CharacterID <= 0 then
          return false
        end
        if type(Rule.SystemFunctionType) == "number" then
          if Rule.SystemFunctionType <= 0 then
            return false
          end
          return Rule.DisableToast == nil and true or type(Rule.DisableToast) == "number"
        end
        return false
      end
      return false
    end
    return false
  end
  return false
end
function s_CSM_SSO_CharacterFuncControll:OnCurrentCharacterChanged(CurrentCharacterID)
  if type(CurrentCharacterID) == "number" then
    self:ApplyCharacterRules(CurrentCharacterID)
    return
  end
end
function s_CSM_SSO_CharacterFuncControll:ApplyCharacterRules(CharacterID)
  if self.CurrentCharacterID == CharacterID then
    return
  end
  local NewRules = self.RulesByCharacterID[CharacterID] or {}
  local AffectedFunctionSet = {}
  local DisabledFunctionList = {}
  local EnabledFunctionList = {}
  local PreviousCharacterID = self.CurrentCharacterID
  for SystemFunctionType, OldRule in pairs(self.AppliedFunctionMap) do
    local NewRule = NewRules[SystemFunctionType]
    if NewRule then
      if OldRule.DisableToast ~= NewRule.DisableToast then
        _SP.SystemFunctionController:StopSystemFunctionDisable(SystemFunctionType, SystemDisableSource.CurrentCharacter)
        _SP.SystemFunctionController:SetSystemFunctionDisable(SystemFunctionType, SystemDisableSource.CurrentCharacter, {ToastID = NewRule.DisableToast})
        AffectedFunctionSet[SystemFunctionType] = true
      end
    else
      _SP.SystemFunctionController:StopSystemFunctionDisable(SystemFunctionType, SystemDisableSource.CurrentCharacter)
      AffectedFunctionSet[SystemFunctionType] = true
      EnabledFunctionList[#EnabledFunctionList + 1] = SystemFunctionType
    end
  end
  for SystemFunctionType_2, NewRule_2 in pairs(NewRules) do
    if not self.AppliedFunctionMap[SystemFunctionType_2] then
      _SP.SystemFunctionController:SetSystemFunctionDisable(SystemFunctionType_2, SystemDisableSource.CurrentCharacter, {ToastID = NewRule_2.DisableToast})
      AffectedFunctionSet[SystemFunctionType_2] = true
      DisabledFunctionList[#DisabledFunctionList + 1] = SystemFunctionType_2
    end
  end
  self.AppliedFunctionMap = {}
  for SystemFunctionType_3, Rule in pairs(NewRules) do
    self.AppliedFunctionMap[SystemFunctionType_3] = Rule
  end
  self.CurrentCharacterID = CharacterID
  for SystemFunctionType_4 in pairs(AffectedFunctionSet) do
    _SP.SystemFunctionController:CheckAndApplyEnableStateChanged(SystemFunctionType_4)
  end
  if 0 < #DisabledFunctionList then
    _SP.Logger.LogFormat("[%s] CurrentCharacter %s -> %s, DisabledSystems=[%s], EnabledSystems(CurrentCharacter source removed)=[%s]", SystemLogName, tostring(PreviousCharacterID), tostring(CharacterID), self:BuildSystemFunctionLogText(DisabledFunctionList), self:BuildSystemFunctionLogText(EnabledFunctionList))
  elseif 0 < #EnabledFunctionList then
    _SP.Logger.LogFormat("[%s] CurrentCharacter %s -> %s, DisabledSystems=[%s], EnabledSystems(CurrentCharacter source removed)=[%s]", SystemLogName, tostring(PreviousCharacterID), tostring(CharacterID), self:BuildSystemFunctionLogText(DisabledFunctionList), self:BuildSystemFunctionLogText(EnabledFunctionList))
  end
end
function s_CSM_SSO_CharacterFuncControll:BuildSystemFunctionLogText(SystemFunctionTypeList)
  if #SystemFunctionTypeList == 0 then
    return "None"
  end
  table.sort(SystemFunctionTypeList)
  local SystemTextList = {}
  for _k0, SystemFunctionType in ipairs(SystemFunctionTypeList) do
    local SystemName = _SP.SystemFunctionController:GetSystemNameByID(SystemFunctionType)
    SystemTextList[#SystemTextList + 1] = string.format("%s(%d)", SystemName, SystemFunctionType)
  end
  return table.concat(SystemTextList, ", ")
end
function s_CSM_SSO_CharacterFuncControll:ClearAppliedRules()
  local AffectedFunctionSet = {}
  for SystemFunctionType in pairs(self.AppliedFunctionMap) do
    _SP.SystemFunctionController:StopSystemFunctionDisable(SystemFunctionType, SystemDisableSource.CurrentCharacter)
    AffectedFunctionSet[SystemFunctionType] = true
  end
  self.AppliedFunctionMap = {}
  self.CurrentCharacterID = nil
  for SystemFunctionType_2 in pairs(AffectedFunctionSet) do
    _SP.SystemFunctionController:CheckAndApplyEnableStateChanged(SystemFunctionType_2)
  end
end
function s_CSM_SSO_CharacterFuncControll:GetCurrentCharacterDisableFunctionList()
  local Result = {}
  for _k0, Rule in pairs(self.AppliedFunctionMap) do
    Result[#Result + 1] = {
      ConfigID = Rule.ID,
      SystemFunctionType = Rule.SystemFunctionType,
      ToastID = Rule.DisableToast,
    }
  end
  table.sort(Result, self.SortRuleByConfigID)
  for _k1, Item in ipairs(Result) do
    Item.ConfigID = nil
  end
  return Result
end
function s_CSM_SSO_CharacterFuncControll.SortRuleByConfigID(Left, Right)
  return Left.ConfigID < Right.ConfigID
end
return s_CSM_SSO_CharacterFuncControll