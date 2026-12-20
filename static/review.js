function toggleInput(input, visible) {
  input.closest("label").hidden = !visible;
  input.disabled = !visible;
  input.required = visible;
  if (!visible) input.value = "";
}

function setEvidenceInput(input, label, placeholder, field) {
  toggleInput(input, Boolean(label));
  input.closest("label").querySelector("span").textContent = label;
  input.placeholder = placeholder;
  input.type = field.endsWith("日期") ? "date" : "text";
}

for (const form of document.querySelectorAll("form.review")) {
  const {target, method, field1, field2, basis, detail} = form.elements;
  const hint = form.querySelector(".review-hint");

  function update() {
    const unmatched = target.value === "0";
    toggleInput(method, !unmatched);
    const multi = method.value === "多字段比对";
    const source = method.value === "原始资料核对";
    toggleInput(field1, multi);
    toggleInput(field2, multi || source);
    field2.closest("label").querySelector("span").textContent = source ? "核对字段" : "核验字段 2";
    if (multi && field1.value && field1.value === field2.value) {
      field2.value = "";
      detail.value = "";
    }
    for (const option of field2.options) {
      option.disabled = Boolean(field1.value) && option.value === field1.value;
    }
    let label = "", example = "", help = "请先核对原始资料，再选择对应实体和匹配方式。";
    if (unmatched) {
      label = "未匹配原因";
      example = "例如，仅有姓名，缺少其他资料";
      help = "保存后标记为已核验未匹配。有新证据时可以继续匹配。";
    } else if (multi) {
      label = "来源中的值 1";
      help = "选择两个不同字段，分别填写来源中的实际值。每项只填一个值，系统会逐项核对。";
    } else if (source) {
      label = "原始资料出处";
      example = "文件名及页码、公告编号或网址";
      help = "注明可追溯的出处，并从原文抄录一项可核对的值。请人工确认资料真实可靠。";
    } else if (method.value) {
      label = "来源中的" + form.dataset.code;
      example = "填写标识符原值";
      help = "请从来源中独立查找标识符。缺少标识时请选择其他方式。";
    }
    setEvidenceInput(basis, label, example || "请填写原值", field1.value);
    setEvidenceInput(detail, multi ? "来源中的值 2" : source ? "原文中的值" : "", "请填写原值", field2.value);
    basis.closest("label").classList.toggle("wide", !multi && !unmatched);
    hint.textContent = help;
  }

  form.addEventListener("change", ({target: changed}) => {
    if (changed === method || changed === target) {
      field1.value = field2.value = basis.value = detail.value = "";
    }
    if (changed === field1) basis.value = "";
    if (changed === field2) detail.value = "";
    if ([target, method, field1, field2].includes(changed)) update();
  });
  update();
}
