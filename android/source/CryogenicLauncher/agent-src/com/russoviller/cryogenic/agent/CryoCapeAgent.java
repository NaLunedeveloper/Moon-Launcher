package com.russoviller.cryogenic.agent;

import moe.yushi.authlibinjector.internal.org.objectweb.asm.ClassReader;
import moe.yushi.authlibinjector.internal.org.objectweb.asm.ClassVisitor;
import moe.yushi.authlibinjector.internal.org.objectweb.asm.ClassWriter;
import moe.yushi.authlibinjector.internal.org.objectweb.asm.MethodVisitor;
import moe.yushi.authlibinjector.internal.org.objectweb.asm.Opcodes;

import java.io.FileInputStream;
import java.io.InputStreamReader;
import java.io.Reader;
import java.lang.instrument.ClassFileTransformer;
import java.lang.instrument.Instrumentation;
import java.lang.reflect.Constructor;
import java.lang.reflect.Method;
import java.nio.charset.StandardCharsets;
import java.security.KeyFactory;
import java.security.PrivateKey;
import java.security.ProtectionDomain;
import java.security.Signature;
import java.security.spec.PKCS8EncodedKeySpec;
import java.util.ArrayList;
import java.util.Base64;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Properties;
import java.util.Set;
import java.util.function.BiFunction;

/**
 * Cryogenic cape agent: shows the launcher cape on the local player on any server.
 *
 * Servers send the player's textures themselves (online-mode: the Mojang ones, with the Microsoft
 * cape; offline-mode: none, or the ones from a skin plugin). The launcher cape only existed in the
 * launcher's own profile server, so on servers the player got no cape or the Microsoft one.
 *
 * This agent hooks authlib (not obfuscated in any Minecraft version) where the client reads a
 * player's textures, and only for the local player (same name or UUID) swaps the CAPE for the
 * launcher one (and fills the SKIN when the server sent none):
 *  - authlib &lt; 6 (MC &lt;= 1.20.1): YggdrasilMinecraftSessionService.getTextures(GameProfile, boolean) -> Map
 *  - authlib 6+ (MC 1.20.2+):     YggdrasilMinecraftSessionService.getPackedTextures(GameProfile) -> Property
 *    (the new property is signed with the key of the launcher's local profile server, which
 *    authlib-injector already trusts).
 *
 * Client side only: other players see what the server sends them.
 * Loaded after authlib-injector (uses its bundled ASM). The injected bytecode only touches
 * java.base types (System properties + BiFunction), so it also works inside module layers (Forge).
 */
public final class CryoCapeAgent implements BiFunction<Object, Object, Object> {

    private static final String SESSION_SERVICE = "com/mojang/authlib/yggdrasil/YggdrasilMinecraftSessionService";
    private static final String HOOK_KEY = "cryo.capeHook";

    private final Set<String> names = new HashSet<>();
    private final Set<String> uuids = new HashSet<>();
    private final String capeUrl;
    private final String skinUrl;
    private final boolean slim;
    private final PrivateKey key;
    private boolean warned;

    private CryoCapeAgent(Properties p) throws Exception {
        for (String n : p.getProperty("names", "").split(",")) if (!n.trim().isEmpty()) names.add(n.trim().toLowerCase(Locale.ROOT));
        for (String u : p.getProperty("uuids", "").split(",")) if (!u.trim().isEmpty()) uuids.add(u.trim().replace("-", "").toLowerCase(Locale.ROOT));
        capeUrl = emptyToNull(p.getProperty("cape"));
        skinUrl = emptyToNull(p.getProperty("skin"));
        slim = Boolean.parseBoolean(p.getProperty("slim", "false"));
        String k = emptyToNull(p.getProperty("key"));
        key = k == null ? null : KeyFactory.getInstance("RSA").generatePrivate(new PKCS8EncodedKeySpec(Base64.getDecoder().decode(k)));
    }

    private static String emptyToNull(String s) {
        return s == null || s.trim().isEmpty() ? null : s.trim();
    }

    public static void premain(String args, Instrumentation inst) {
        start(args, inst);
    }

    public static void agentmain(String args, Instrumentation inst) {
        start(args, inst);
    }

    private static void start(String args, Instrumentation inst) {
        try {
            if (args == null || args.trim().isEmpty()) return;
            Properties p = new Properties();
            try (Reader r = new InputStreamReader(new FileInputStream(args.trim()), StandardCharsets.UTF_8)) {
                p.load(r);
            }
            CryoCapeAgent hook = new CryoCapeAgent(p);
            if (hook.capeUrl == null) return;
            System.getProperties().put(HOOK_KEY, hook);
            inst.addTransformer(new Transformer());
            System.out.println("[CryoCapeAgent] Launcher cape enabled for " + hook.names);
        } catch (Throwable t) {
            System.err.println("[CryoCapeAgent] Disabled: " + t);
        }
    }

    // ------------------------------------------------------------------ bytecode

    private static final class Transformer implements ClassFileTransformer {
        @Override
        public byte[] transform(ClassLoader loader, String className, Class<?> redefined, ProtectionDomain pd, byte[] bytes) {
            if (!SESSION_SERVICE.equals(className)) return null;
            try {
                ClassReader reader = new ClassReader(bytes);
                ClassWriter writer = new ClassWriter(reader, ClassWriter.COMPUTE_MAXS);
                final boolean[] changed = {false};
                reader.accept(new ClassVisitor(Opcodes.ASM9, writer) {
                    @Override
                    public MethodVisitor visitMethod(int access, String name, String desc, String sig, String[] ex) {
                        MethodVisitor mv = super.visitMethod(access, name, desc, sig, ex);
                        if ((access & Opcodes.ACC_STATIC) != 0) return mv;
                        String returnType = null;
                        if ("getTextures".equals(name) && "(Lcom/mojang/authlib/GameProfile;Z)Ljava/util/Map;".equals(desc)) {
                            returnType = "java/util/Map";
                        } else if ("getPackedTextures".equals(name) && "(Lcom/mojang/authlib/GameProfile;)Lcom/mojang/authlib/properties/Property;".equals(desc)) {
                            returnType = "com/mojang/authlib/properties/Property";
                        }
                        if (returnType == null) return mv;
                        changed[0] = true;
                        final String cast = returnType;
                        return new MethodVisitor(Opcodes.ASM9, mv) {
                            @Override
                            public void visitInsn(int opcode) {
                                if (opcode == Opcodes.ARETURN) {
                                    // result = ((BiFunction) System.getProperties().get(HOOK_KEY)).apply(profile, result)
                                    super.visitMethodInsn(Opcodes.INVOKESTATIC, "java/lang/System", "getProperties", "()Ljava/util/Properties;", false);
                                    super.visitLdcInsn(HOOK_KEY);
                                    super.visitMethodInsn(Opcodes.INVOKEVIRTUAL, "java/util/Properties", "get", "(Ljava/lang/Object;)Ljava/lang/Object;", false);
                                    super.visitTypeInsn(Opcodes.CHECKCAST, "java/util/function/BiFunction");
                                    super.visitInsn(Opcodes.SWAP);
                                    super.visitVarInsn(Opcodes.ALOAD, 1);
                                    super.visitInsn(Opcodes.SWAP);
                                    super.visitMethodInsn(Opcodes.INVOKEINTERFACE, "java/util/function/BiFunction", "apply",
                                            "(Ljava/lang/Object;Ljava/lang/Object;)Ljava/lang/Object;", true);
                                    super.visitTypeInsn(Opcodes.CHECKCAST, cast);
                                }
                                super.visitInsn(opcode);
                            }
                        };
                    }
                }, 0);
                if (!changed[0]) return null;
                System.out.println("[CryoCapeAgent] Hooked " + className.replace('/', '.'));
                return writer.toByteArray();
            } catch (Throwable t) {
                System.err.println("[CryoCapeAgent] Failed to hook " + className + ": " + t);
                return null;
            }
        }
    }

    // ------------------------------------------------------------------ hook

    @Override
    public Object apply(Object profile, Object result) {
        try {
            if (profile == null || !isLocalPlayer(profile)) return result;
            ClassLoader loader = profile.getClass().getClassLoader();
            if (result instanceof Map || result == null && returnsMapStyle(loader)) {
                return patchMap(loader, (Map<?, ?>) result);
            }
            return patchProperty(loader, profile, result);
        } catch (Throwable t) {
            if (!warned) {
                warned = true;
                System.err.println("[CryoCapeAgent] Could not apply the cape: " + t);
            }
            return result;
        }
    }

    /** null result: which authlib is it? (authlib 6+ has MinecraftProfileTextures) */
    private static boolean returnsMapStyle(ClassLoader loader) {
        try {
            Class.forName("com.mojang.authlib.minecraft.MinecraftProfileTextures", false, loader);
            return false;
        } catch (Throwable t) {
            return true;
        }
    }

    private boolean isLocalPlayer(Object profile) throws Exception {
        String name = (String) call(profile, "getName", "name");
        if (name != null && names.contains(name.toLowerCase(Locale.ROOT))) return true;
        Object id = call(profile, "getId", "id");
        return id != null && uuids.contains(id.toString().replace("-", "").toLowerCase(Locale.ROOT));
    }

    private static Object call(Object target, String... methods) {
        for (String m : methods) {
            try {
                Method method = target.getClass().getMethod(m);
                return method.invoke(target);
            } catch (Throwable ignored) {
            }
        }
        return null;
    }

    @SuppressWarnings({"unchecked", "rawtypes"})
    private Map<Object, Object> patchMap(ClassLoader loader, Map<?, ?> original) throws Exception {
        Class<?> typeClass = Class.forName("com.mojang.authlib.minecraft.MinecraftProfileTexture$Type", false, loader);
        Class<?> textureClass = Class.forName("com.mojang.authlib.minecraft.MinecraftProfileTexture", false, loader);
        Constructor<?> ctor = textureClass.getConstructor(String.class, Map.class);
        Map<Object, Object> out = new LinkedHashMap<>();
        if (original != null) out.putAll(original);
        Object capeType = Enum.valueOf((Class<Enum>) typeClass, "CAPE");
        out.put(capeType, ctor.newInstance(capeUrl, null));
        Object skinType = Enum.valueOf((Class<Enum>) typeClass, "SKIN");
        if (!out.containsKey(skinType) && skinUrl != null) {
            Map<String, String> meta = null;
            if (slim) {
                meta = new LinkedHashMap<>();
                meta.put("model", "slim");
            }
            out.put(skinType, ctor.newInstance(skinUrl, meta));
        }
        return out;
    }

    @SuppressWarnings("unchecked")
    private Object patchProperty(ClassLoader loader, Object profile, Object original) throws Exception {
        if (key == null) return original;
        Class<?> propertyClass = original != null ? original.getClass() : Class.forName("com.mojang.authlib.properties.Property", false, loader);
        Map<String, Object> payload = null;
        if (original != null) {
            String value = (String) call(original, "value", "getValue");
            if (value != null) {
                Object parsed = new Json(new String(Base64.getDecoder().decode(value), StandardCharsets.UTF_8)).parse();
                if (parsed instanceof Map) payload = (Map<String, Object>) parsed;
            }
        }
        if (payload == null) {
            payload = new LinkedHashMap<>();
            payload.put("timestamp", System.currentTimeMillis());
            Object id = call(profile, "getId", "id");
            if (id != null) payload.put("profileId", id.toString().replace("-", ""));
            Object name = call(profile, "getName", "name");
            if (name != null) payload.put("profileName", name.toString());
        }
        Object texturesObj = payload.get("textures");
        Map<String, Object> textures = texturesObj instanceof Map ? (Map<String, Object>) texturesObj : new LinkedHashMap<>();
        payload.put("textures", textures);
        Map<String, Object> cape = new LinkedHashMap<>();
        cape.put("url", capeUrl);
        textures.put("CAPE", cape);
        if (!textures.containsKey("SKIN") && skinUrl != null) {
            Map<String, Object> skin = new LinkedHashMap<>();
            skin.put("url", skinUrl);
            if (slim) {
                Map<String, Object> meta = new LinkedHashMap<>();
                meta.put("model", "slim");
                skin.put("metadata", meta);
            }
            textures.put("SKIN", skin);
        }
        String value = Base64.getEncoder().encodeToString(Json.write(payload).getBytes(StandardCharsets.UTF_8));
        Signature signature = Signature.getInstance("SHA1withRSA");
        signature.initSign(key);
        signature.update(value.getBytes(StandardCharsets.UTF_8));
        String signed = Base64.getEncoder().encodeToString(signature.sign());
        return propertyClass.getConstructor(String.class, String.class, String.class).newInstance("textures", value, signed);
    }

    // ------------------------------------------------------------------ tiny JSON (textures payload only)

    private static final class Json {
        private final String s;
        private int i;

        Json(String s) {
            this.s = s;
        }

        Object parse() {
            ws();
            Object v = value();
            ws();
            return v;
        }

        private void ws() {
            while (i < s.length() && Character.isWhitespace(s.charAt(i))) i++;
        }

        private Object value() {
            ws();
            char c = s.charAt(i);
            if (c == '{') {
                i++;
                Map<String, Object> m = new LinkedHashMap<>();
                ws();
                if (s.charAt(i) == '}') { i++; return m; }
                while (true) {
                    ws();
                    String k = string();
                    ws();
                    i++; // :
                    m.put(k, value());
                    ws();
                    char d = s.charAt(i++);
                    if (d == '}') return m;
                }
            }
            if (c == '[') {
                i++;
                List<Object> l = new ArrayList<>();
                ws();
                if (s.charAt(i) == ']') { i++; return l; }
                while (true) {
                    l.add(value());
                    ws();
                    char d = s.charAt(i++);
                    if (d == ']') return l;
                }
            }
            if (c == '"') return string();
            if (s.startsWith("true", i)) { i += 4; return Boolean.TRUE; }
            if (s.startsWith("false", i)) { i += 5; return Boolean.FALSE; }
            if (s.startsWith("null", i)) { i += 4; return null; }
            int start = i;
            while (i < s.length() && "+-0123456789.eE".indexOf(s.charAt(i)) >= 0) i++;
            String num = s.substring(start, i);
            if (num.contains(".") || num.contains("e") || num.contains("E")) return Double.parseDouble(num);
            return Long.parseLong(num);
        }

        private String string() {
            StringBuilder b = new StringBuilder();
            i++; // "
            while (true) {
                char c = s.charAt(i++);
                if (c == '"') return b.toString();
                if (c == '\\') {
                    char e = s.charAt(i++);
                    switch (e) {
                        case 'n': b.append('\n'); break;
                        case 't': b.append('\t'); break;
                        case 'r': b.append('\r'); break;
                        case 'b': b.append('\b'); break;
                        case 'f': b.append('\f'); break;
                        case 'u': b.append((char) Integer.parseInt(s.substring(i, i + 4), 16)); i += 4; break;
                        default: b.append(e);
                    }
                } else {
                    b.append(c);
                }
            }
        }

        @SuppressWarnings("unchecked")
        static String write(Object v) {
            StringBuilder b = new StringBuilder();
            write(b, v);
            return b.toString();
        }

        @SuppressWarnings("unchecked")
        private static void write(StringBuilder b, Object v) {
            if (v == null) {
                b.append("null");
            } else if (v instanceof Map) {
                b.append('{');
                boolean first = true;
                for (Map.Entry<String, Object> e : ((Map<String, Object>) v).entrySet()) {
                    if (!first) b.append(',');
                    first = false;
                    quote(b, e.getKey());
                    b.append(':');
                    write(b, e.getValue());
                }
                b.append('}');
            } else if (v instanceof List) {
                b.append('[');
                boolean first = true;
                for (Object o : (List<Object>) v) {
                    if (!first) b.append(',');
                    first = false;
                    write(b, o);
                }
                b.append(']');
            } else if (v instanceof String) {
                quote(b, (String) v);
            } else {
                b.append(v);
            }
        }

        private static void quote(StringBuilder b, String s) {
            b.append('"');
            for (int k = 0; k < s.length(); k++) {
                char c = s.charAt(k);
                switch (c) {
                    case '"': b.append("\\\""); break;
                    case '\\': b.append("\\\\"); break;
                    case '\n': b.append("\\n"); break;
                    case '\r': b.append("\\r"); break;
                    case '\t': b.append("\\t"); break;
                    default:
                        if (c < 0x20) b.append(String.format("\\u%04x", (int) c));
                        else b.append(c);
                }
            }
            b.append('"');
        }
    }
}
