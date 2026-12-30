# -*- coding: utf-8 -*-
"""وصفات مركبة: سلسلة أدوات تخرج مخرجات كل خطوة مدخلًا للتالية."""
from .registry import tool_by_id
from .common import result

def run_recipe(steps, files, out_dir):
    """steps: قائمة معرفات أدوات. الملفات الأولى تدخل الخطوة الأولى."""
    if not steps:
        raise ValueError("الوصفة فارغة")
    current = list(files)
    all_outputs = []
    messages = []
    for tool_id in steps:
        tool = tool_by_id(tool_id)
        if tool is None:
            raise ValueError(f"أداة غير معروفة في الوصفة: {tool_id}")
        kwargs = {}
        for param in tool.params:
            if param["kind"] == "files":
                kwargs[param["name"]] = current
            elif param["kind"] == "file":
                kwargs[param["name"]] = current[0] if current else ""
            else:
                kwargs[param["name"]] = param["default"]
        r = tool.func(out_dir=out_dir, **kwargs)
        current = r["outputs"]
        all_outputs.extend(r["outputs"])
        messages.append(f"{tool.title}: {r['message'].splitlines()[0] if r['message'] else ''}")
    return result(current, "\n".join(messages))
