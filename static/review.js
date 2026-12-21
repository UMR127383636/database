// “保留未匹配”只提交原因。其余选项与 /review 的三种核验方式对应。
for (const form of document.querySelectorAll("form[data-review]")) {
  const {target, method, basis, detail} = form.elements;
  const label = form.querySelector("[data-basis-label]");

  function syncReview() {
    const unmatched = target.value === "0";
    if (unmatched) method.value = "";
    method.disabled = unmatched;
    method.required = !unmatched && target.value !== "";
    const pair = ["多字段比对", "原始资料核对"].includes(method.value);
    detail.disabled = !pair;
    detail.required = pair;
    detail.closest("label").hidden = !pair;
    label.textContent = unmatched ? "未匹配原因" : "核验依据";
    basis.placeholder = unmatched ? "请说明暂时无法确认的原因" :
      method.value === "标识符比对" ? "填写来源中的标识符原值" : "填写比对信息或原始资料出处";
    const length = Array.from(basis.value.trim()).length + Array.from(detail.value.trim()).length;
    basis.setCustomValidity(!basis.value.trim() && basis.value ? "请填写有效内容" : "");
    detail.setCustomValidity(pair && length > 499 ? "两项核验依据合计不能超过 499 个字符" : "");
  }

  for (const select of [target, method]) {
    let previous = select.value;
    select.addEventListener("change", () => {
      // 切换实体或证据类型时，避免把上一份依据提交到新的目标。
      if (previous || target.value === "0") {
        basis.value = "";
        detail.value = "";
      }
      previous = select.value;
      syncReview();
    });
  }
  basis.addEventListener("input", syncReview);
  detail.addEventListener("input", syncReview);
  syncReview();
}
