local SM_Common_CharacterSkin = _SP.MakeClass(_SP.CommonDefine.LuaFilePath.SubModuleBase_UI)
local SubModuleBaseUIClass = SM_Common_CharacterSkin.Super
SM_Common_CharacterSkin.SubModuleConfig = _SP.MakeClass("Module/CommonSubModule/SubModule_CharacterSkin/SMC_Common_CharacterSkin"):New()
SM_Common_CharacterSkin.SystemListConfig = _SP.MakeClass("Module/CommonSubModule/SubModule_CharacterSkin/SL_Common_CharacterSkin"):New()
function SM_Common_CharacterSkin:OnConstruct(MainModuleConfig)
  self._deactive_timer = _SP.DeclarationUtil.LuaTimerEvent()
  self._deactive_timer:Bind(self, self.OnDeactiveWaitEnd)
  self._is_deactive_waiting = false
end
function SM_Common_CharacterSkin:OnInitialize(MainModuleConfig)
  self.DataSystem = self:GetSubModuleSystem("Data")
  self.SequenceSystem = self:GetSubModuleSystem("Sequence")
  self.HandleProxy = self:InitializeSystemFunctionHandle({SystemFunctionType = _SP.SystemFunctionController.Config.SystemFunctionType.CharacterSkin, WidgetName = "UMG_CharacterSkin_Main"})
end
function SM_Common_CharacterSkin:OnUnInitialize()
  if self._deactive_timer ~= nil then
    self._deactive_timer:Reset()
  end
  self._is_deactive_waiting = false
end
function SM_Common_CharacterSkin:NeedAutoTickSystem()
  return true
end
function SM_Common_CharacterSkin:NeedAutoTickSubModule()
  return true
end
function SM_Common_CharacterSkin:OnCoreTick(DeltaTime)
  if self._deactive_timer ~= nil then
    self._deactive_timer:TickEvent(DeltaTime)
  end
end
function SM_Common_CharacterSkin:OnSystemFunctionLoad(Params, WaitingList, SystemFunctionType)
  if self.DataSystem == nil then
    _SP.Logger.LogWarn("SM_Common_CharacterSkin:OnSystemFunctionLoad system is nil")
    return
  end
  if self.SequenceSystem == nil then
    _SP.Logger.LogWarn("SM_Common_CharacterSkin:OnSystemFunctionLoad system is nil")
    return
  end
  if self.DataSystem:ParseShowParams(Params) then
    self.SequenceSystem:PrepareShow(WaitingList, self.DataSystem:GetShowPawnID(), self.DataSystem:GetShowPawnSkinID())
    return
  end
end
function SM_Common_CharacterSkin:OnSystemFunctionUnLoad(Params, SystemFunctionType)
  _SP.Logger.LogWithGFrameNumber("SM_Common_CharacterSkin:OnSystemFunctionUnLoad")
  if self._deactive_timer ~= nil then
    self._deactive_timer:Reset()
  end
  self._is_deactive_waiting = false
  if self.SequenceSystem ~= nil then
    self.SequenceSystem:ReleaseShow()
  end
  if self.DataSystem ~= nil then
    self.DataSystem:ReleaseShow()
  end
end
function SM_Common_CharacterSkin:OnSystemFunctionDeActive(Params, SystemFunctionType)
  _SP.Logger.LogWithGFrameNumber("SM_Common_CharacterSkin:OnSystemFunctionDeActive")
  local WidgetName = self.HandleProxy ~= nil and self.HandleProxy.FunctionHandleParam ~= nil and self.HandleProxy.FunctionHandleParam.WidgetName or nil
  if self.SequenceSystem == nil then
    _SP.Logger.LogWarn("SM_Common_CharacterSkin:OnSystemFunctionDeActive invalid SequenceSystem or WidgetName")
    if self.HandleProxy ~= nil then
      self.HandleProxy:OnSystemFunctionDeActiveFinish()
    end
    return
  end
  if WidgetName == nil then
    _SP.Logger.LogWarn("SM_Common_CharacterSkin:OnSystemFunctionDeActive invalid SequenceSystem or WidgetName")
    if self.HandleProxy ~= nil then
      self.HandleProxy:OnSystemFunctionDeActiveFinish()
    end
    return
  end
  if self.SequenceSystem:BeginExit() then
    self._is_deactive_waiting = true
    if self._deactive_timer == nil then
      _SP.Logger.LogError("SM_Common_CharacterSkin:OnSystemFunctionDeActive deactive timer is nil, skip black fade wait")
      self:OnDeactiveWaitEnd()
    else
      local FadeInWaitSeconds = _SP.ModuleManager.ModuleManagerConfig.BlackBoardFadeInTime * 1.5
      _SP.Logger.LogWithGFrameNumber("SM_Common_CharacterSkin:OnSystemFunctionDeActive wait black fade in for %s seconds", tostring(FadeInWaitSeconds))
      self._deactive_timer:Start(false, FadeInWaitSeconds)
    end
  end
  local Controller = self.ViewModel ~= nil and self.ViewModel:GetWidgetLuaObject(WidgetName) or nil
  if Controller == nil then
    self.SequenceSystem:NotifyWidgetExitReady()
  elseif Controller.bIsShow then
    self:CloseWidget(WidgetName)
  else
    self.SequenceSystem:NotifyWidgetExitReady()
  end
end
function SM_Common_CharacterSkin:OnDeactiveWaitEnd()
  if self._is_deactive_waiting then
    _SP.Logger.LogWithGFrameNumber("SM_Common_CharacterSkin:OnDeactiveWaitEnd")
    self._is_deactive_waiting = false
    if self._deactive_timer ~= nil then
      self._deactive_timer:Reset()
    end
    if self.SequenceSystem ~= nil then
      self.SequenceSystem:PrepareExit()
    end
    if self.DataSystem ~= nil then
      self.DataSystem:PrepareExit()
    end
    return
  end
end
function SM_Common_CharacterSkin:OnControllerFadeOutAnimationEnd(WidgetName, ControllerID, SystemFunctionType)
  local bSelfSystemFunction
  if self.HandleProxy == nil then
    bSelfSystemFunction = false
  elseif self.HandleProxy.FunctionHandleParam == nil then
    bSelfSystemFunction = false
  else
    bSelfSystemFunction = self.HandleProxy.FunctionHandleParam.SystemFunctionType == SystemFunctionType
  end
  if self.SequenceSystem == nil then
    SubModuleBaseUIClass.OnControllerFadeOutAnimationEnd(self, WidgetName, ControllerID, SystemFunctionType)
    return
  end
  if bSelfSystemFunction then
    if self.SequenceSystem:NotifyWidgetExitReady() then
      return
    end
    SubModuleBaseUIClass.OnControllerFadeOutAnimationEnd(self, WidgetName, ControllerID, SystemFunctionType)
    return
  end
  SubModuleBaseUIClass.OnControllerFadeOutAnimationEnd(self, WidgetName, ControllerID, SystemFunctionType)
end
function SM_Common_CharacterSkin:OnSystemFunctionActive(Params, SystemFunctionType)
  if self.DataSystem == nil then
    _SP.Logger.LogWarn("SM_Common_CharacterSkin:OnSystemFunctionActive invalid show params")
    self.HandleProxy:OnSystemFunctionActiveFinish()
    self:TryExitSystem()
    return
  end
  if self.DataSystem:IsShowParamsValid() then
    self.ViewModel:OpenWidget("UMG_CharacterSkin_Main")
    return
  end
  _SP.Logger.LogWarn("SM_Common_CharacterSkin:OnSystemFunctionActive invalid show params")
  self.HandleProxy:OnSystemFunctionActiveFinish()
  self:TryExitSystem()
end
function SM_Common_CharacterSkin:TryExitSystem()
  return self.HandleProxy:TryExitSystem()
end
function SM_Common_CharacterSkin:OpenCharacterViewPortrait(CharacterID, SkinIDList, SkinID)
  local luaWidget = self.ViewModel:GetWidgetLuaObject("UMG_CharacterIdentity_ViewPortrait_New")
  luaWidget:PreparePortraitData(CharacterID, SkinIDList, SkinID)
  self.ViewModel:OpenWidget("UMG_CharacterIdentity_ViewPortrait_New")
end
return SM_Common_CharacterSkin