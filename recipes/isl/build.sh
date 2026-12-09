PKG_CODE="SSTisl"
VERSION="0.27"
URL="https://libisl.sourceforge.io/isl-0.27.tar.xz"
SHA256="6d8babb59e7b672e8cb7870e874f3f7b813b6e00e6af3f8b04f7579965643d5c"

build_isl() {
    banner "Building: isl ${VERSION}"
    local dest="${STAGING}/isl"
    rm -rf "$dest" "${WORK}/isl-${VERSION}"

    download "${URL}" "${SOURCES}/isl-${VERSION}.tar.xz"
    verify_sha256 "${SOURCES}/isl-${VERSION}.tar.xz" "${SHA256}"
    cd "$WORK" && tar xf "${SOURCES}/isl-${VERSION}.tar.xz"

    local isl_build_dir="${WORK}/isl-build"
    rm -rf "${isl_build_dir}"
    mkdir -p "${isl_build_dir}"
    cd "${isl_build_dir}"

    # ISL's configure has two cross-compile bugs:
    #   1. It does `cd $prefix && pwd` to check the install dir isn't
    #      the source/build dir — fails because /opt/sst doesn't exist
    #      on the Linux build host.
    #   2. Its CC_FOR_BUILD link test appends $LIBS (the cross Solaris
    #      libs: -lsolcompat -lnsl -lsocket) which don't exist on the
    #      build host.
    log "  Patching ISL configure for cross-compilation..."
    mkdir -p "${PREFIX}"
    sed -i \
        -e 's/\$LDFLAGS_FOR_BUILD conftest\.\$ac_ext \$LIBS/\$LDFLAGS_FOR_BUILD conftest.\$ac_ext/g' \
        "${WORK}/isl-${VERSION}/configure"

    log "  Configuring isl..."
    "${WORK}/isl-${VERSION}/configure" \
        --host="${TARGET}" \
        --build="${BUILD}" \
        --prefix="${PREFIX}" \
        --with-sysroot="${SYSROOT}" \
        --with-gmp=system \
        --disable-static \
        CC="${CC}" \
        CXX="${CXX}" \
        AR="${AR}" \
        AS="${AS}" \
        LD="${LD}" \
        RANLIB="${RANLIB}" \
        STRIP="${STRIP}" \
        NM="${NM}" \
        CC_FOR_BUILD="gcc" \
        CFLAGS="${COMMON_CFLAGS} -w" \
        CXXFLAGS="${COMMON_CFLAGS} -w" \
        CPPFLAGS="${COMMON_CPPFLAGS}" \
        LDFLAGS="${COMMON_LDFLAGS}" \
        LDFLAGS_FOR_BUILD="" \
        LIBS="${COMMON_LIBS} -lgmp" \
        > "${LOGS}/isl-configure.log" 2>&1 \
    || {
        log "  Configure FAILED — last 50 lines of stdout/stderr:"
        tail -50 "${LOGS}/isl-configure.log"
        if [ -f "${isl_build_dir}/config.log" ]; then
            log "  --- config.log link-test stanza ---"
            sed -n '/configure:[0-9]*: checking whether the C compiler works/,/configure: error: C compiler cannot create executables/p' \
                "${isl_build_dir}/config.log" | head -100
            log "  --- end config.log stanza ---"
        fi
        return 1
    }

    # Build only the library — skip test programs (isl_test, isl_test2)
    # which are noinst_PROGRAMS that can't link on the build host.
    log "  Building isl..."
    logged_make "${LOGS}/isl-make.log" -j"${NPROC}" \
        noinst_PROGRAMS="" TESTS=""

    log "  Installing isl to staging..."
    logged_make "${LOGS}/isl-install.log" install DESTDIR="${dest}" \
        noinst_PROGRAMS="" TESTS=""

    # Stage headers and libs for downstream
    cp -rP "${dest}${PREFIX}/lib"/libisl.* "${SYSROOT}${PREFIX}/lib/" 2>/dev/null || true
    cp -r  "${dest}${PREFIX}/include"/* "${SYSROOT}${PREFIX}/include/" 2>/dev/null || true

    pkg_staging "${PKG_CODE}" "${VERSION}" "${dest}" "${PACKAGES_DIR}/isl"
}
